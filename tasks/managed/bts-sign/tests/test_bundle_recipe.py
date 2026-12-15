"""Test the embedded recipe preparation step without cluster credentials."""

import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import yaml


RECIPE = b"""\
package: fwupd-efi
product_versions: [rhel-10]
signing_steps:
  - id: sign-fwupd-x64
    arch: x86_64
    path: ./usr/libexec/fwupd/efi/fwupdx64.efi.signed
    method: pesign
    key_alias: redhatlkmsigntest
  - id: sign-fwupd-aa64
    arch: aarch64
    path: ./usr/libexec/fwupd/efi/fwupdaa64.efi.signed
    method: pesign
    key_alias: redhatlkmsigntest
"""
COMPONENT = "bts-fwupd-efi"
REPOSITORY = f"quay.io/redhat-user-workloads/dtodorov-tenant/{COMPONENT}"


def digest(data):
    return f"sha256:{hashlib.sha256(data).hexdigest()}"


def write_json(path, data):
    path.write_text(json.dumps(data), encoding="utf-8")


class BundleRecipeTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        root = Path(work.name)
        self.original = root / "original"
        self.original.mkdir()
        self.enriched = root / "enriched"
        task = yaml.safe_load((Path(__file__).resolve().parents[1] / "bts-sign.yaml").read_text())
        script = next(step["script"] for step in task["spec"]["steps"] if step["name"] == "prepare-bts-recipe")
        scope = {"__name__": "bts_recipe_test"}
        exec(compile(script, "prepare-bts-recipe", "exec"), scope)
        self.prepare = scope["main"]
        self.env = patch.dict(os.environ, {
            "PUSH_TYPE": "sign-and-import",
            "DATA_DIR": str(self.original),
            "DATA_PATH": "data.json",
            "SNAPSHOT_PATH": "snapshot.json",
            "RPA_PATH": "rpa.json",
            "RECIPE_WORK_DIR": str(self.enriched),
            "CA_FILE": str(root / "missing-ca"),
        })
        self.env.start()
        self.addCleanup(self.env.stop)

    def fixture(self, recipe=RECIPE, layer_edit=None, data_edit=None, admission_edit=None, snapshot_edit=None):
        self.recipe = recipe
        layer = {
            "digest": digest(recipe),
            "size": len(recipe),
            "mediaType": "text/plain",
            "annotations": {"org.opencontainers.image.title": "bts-signing.yaml"},
        }
        layers = layer_edit(layer) if layer_edit else [layer]
        self.manifest = json.dumps({
            "schemaVersion": 2,
            "artifactType": "application/vnd.rpm.build.v0",
            "layers": layers,
        }).encode()
        self.bundle = f"{REPOSITORY}@{digest(self.manifest)}"
        data = {
            "signOptions": {"btsRecipeSource": "bundle", "allowedComponents": [COMPONENT]},
            "pushOptions": {
                "pushType": "sign-and-import",
                "signAndImportBundle": self.bundle,
                "koji_profile": "brew-stage",
                "koji_import_draft": True,
            },
            "mapping": {"components": [{"name": COMPONENT}]},
        }
        rpa = {"spec": {
            "origin": "dtodorov-tenant",
            "applications": ["bts-e2e-signing-test"],
            "data": json.loads(json.dumps(data)),
        }}
        snapshot = {"components": [{"name": COMPONENT, "containerImage": self.bundle}]}
        if data_edit:
            data_edit(data)
        if admission_edit:
            admission_edit(rpa)
        if snapshot_edit:
            snapshot_edit(snapshot)
        for name, value in (("data", data), ("rpa", rpa), ("snapshot", snapshot)):
            write_json(self.original / f"{name}.json", value)

    def handle_command(self, argv, *, stdout, **_kwargs):
        if argv[0] == "select-oci-auth":
            self.assertEqual(argv[1:], [self.bundle])
            stdout.write(b"{}")
        elif argv[:3] == ["oras", "manifest", "fetch"]:
            self.assertEqual(argv[-1], self.bundle)
            stdout.write(self.manifest)
        elif argv[:3] == ["oras", "blob", "fetch"]:
            self.assertEqual(argv[-2:], ["--output", "-"])
            self.assertTrue(argv[-3].startswith(f"{REPOSITORY}@sha256:"))
            stdout.write(self.recipe)
        else:
            self.fail(f"Unexpected command: {argv}")

    def assert_rejected(self, error, before_fetch=False):
        with patch("subprocess.run", side_effect=self.handle_command) as fetch:
            with self.assertRaisesRegex(ValueError, error):
                self.prepare()
            if before_fetch:
                fetch.assert_not_called()
        self.assertFalse(self.enriched.exists())

    def test_recipe_reaches_existing_worker_shape(self):
        self.fixture()
        original_data = (self.original / "data.json").read_bytes()
        with patch("subprocess.run", side_effect=self.handle_command):
            self.prepare()
        self.assertEqual((self.original / "data.json").read_bytes(), original_data)
        self.assertEqual(
            (self.original / "snapshot.json").read_bytes(), (self.enriched / "snapshot.json").read_bytes(),
        )
        data = json.loads((self.enriched / "data.json").read_text())
        expected = json.loads(original_data)
        expected["signOptions"]["bts"] = {"manifests": {COMPONENT: [yaml.safe_load(RECIPE)]}}
        self.assertEqual(data, expected)

    def test_missing_or_duplicate_layer(self):
        for copies in (0, 2):
            with self.subTest(copies=copies):
                self.fixture(layer_edit=lambda layer: [layer] * copies)
                self.assert_rejected("exactly one")

    def test_invalid_descriptor(self):
        for fields in (
            {"mediaType": "application/json"},
            {"size": 65537},
            {"size": True},
            {"digest": "sha256:bad"},
            {"annotations": {
                "org.opencontainers.image.title": "bts-signing.yaml",
                "io.deis.oras.content.unpack": "true",
            }},
        ):
            with self.subTest(fields=fields):
                self.fixture(layer_edit=lambda layer: [layer | fields])
                self.assert_rejected("invalid|Invalid")

    def test_manifest_and_blob_digest_mismatches(self):
        self.fixture()
        self.manifest += b"\n"
        self.assert_rejected("digest mismatch")
        self.fixture()
        self.recipe = self.recipe.replace(b"x86_64", b"x86_65")
        self.assert_rejected("digest mismatch")

    def test_recipe_rejects_unknown_fields_duplicate_keys_and_wrong_steps(self):
        for recipe, error in (
            (RECIPE + b"unknown: true\n", "both approved"),
            (b"package: fwupd-efi\n" + RECIPE, "Duplicate YAML field"),
            (RECIPE.replace(b"package: fwupd-efi", b"package: &named fwupd-efi"), "anchors"),
            (RECIPE.replace(b"redhatlkmsigntest", b"redhatsecureboot803"), "both approved"),
            (RECIPE.split(b"  - id: sign-fwupd-aa64")[0], "both approved"),
        ):
            with self.subTest(error=error):
                self.fixture(recipe=recipe)
                self.assert_rejected(error)

    def test_reject_before_registry_access(self):
        for edits in (
            {"data_edit": lambda data: data["signOptions"].update(bts={})},
            {"admission_edit": lambda rpa: rpa["spec"]["data"]["signOptions"].pop("btsRecipeSource")},
            {"admission_edit": lambda rpa: rpa["spec"].update(origin="other-tenant")},
            {"admission_edit": lambda rpa: rpa["spec"]["data"]["pushOptions"].update(koji_profile="brew")},
            {"snapshot_edit": lambda snapshot: snapshot["components"][0].update(name="other-component")},
            {"snapshot_edit": lambda snapshot: snapshot["components"].append(
                {"name": "other-component", "containerImage": self.bundle},
            )},
        ):
            with self.subTest(edits=edits):
                self.fixture(**edits)
                self.assert_rejected("scoped", before_fetch=True)

    def test_registry_failure_does_not_prepare_artifact(self):
        self.fixture()
        with patch("subprocess.run", side_effect=subprocess.CalledProcessError(1, "select-oci-auth")):
            with self.assertRaises(subprocess.CalledProcessError):
                self.prepare()
        self.assertFalse(self.enriched.exists())


if __name__ == "__main__":
    unittest.main()
