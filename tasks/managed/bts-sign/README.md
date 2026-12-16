# bts-sign

Submits an InternalRequest for snapshot-based BTS, waits for completion, and returns the
worker's sourceDataArtifact result. Reads signOptions.allowedComponents, signOptions.bts
and signOptions.signKeytab, and Release attribution. With no recipe, returns the
input artifact without submitting an InternalRequest. With a recipe, requires
an updated artifact from the signing worker before downstream import can run.
The sign and sign-and-import test modes require the signing and routing
configuration and bundle pin from the ReleasePlanAdmission. The latter mode
permits only a Brew-stage draft import. The fwupd-efi test admission may
opt in to a recipe layer in the pinned build bundle instead of an inline recipe.

## Parameters

| Name                     | Description                                                                                     | Optional | Default value                                     |
|--------------------------|-------------------------------------------------------------------------------------------------|----------|---------------------------------------------------|
| pushType                 | Release operation; sign and sign-and-import require a recipe, while import allows passthrough   | Yes      | import                                            |
| btsRecipeSource          | Recipe source selected by signOptions.btsRecipeSource (rpa or bundle)                           | Yes      | rpa                                               |
| snapshotPath             | Relative path to the reduced snapshot spec in the input Trusted Artifact                        | No       | -                                                 |
| dataPath                 | Relative path to the merged release data in the input Trusted Artifact                          | No       | -                                                 |
| releasePath              | Relative path to the collected Release JSON used for attribution                                | No       | -                                                 |
| releasePlanAdmissionPath | Relative path to the collected ReleasePlanAdmission JSON, required for sign and sign-and-import | Yes      | ""                                                |
| sourceDataArtifact       | Input Trusted Artifact reference passed to the BTS worker                                       | No       | -                                                 |
| pipelineRunUid           | Release PipelineRun UID for the InternalRequest correlation label                               | No       | -                                                 |
| ociStorage               | OCI repository forwarded to the worker for bundles and release-data artifacts                   | No       | -                                                 |
| ociArtifactExpiresAfter  | Retention of artifacts published by the worker; empty means no expiration                       | Yes      | 1d                                                |
| requestTimeout           | Seconds to wait for the InternalRequest, including pipeline startup                             | Yes      | 2100                                              |
| pipelineTimeout          | Pipeline timeout for the BTS InternalRequest                                                    | Yes      | 0h30m0s                                           |
| taskTimeout              | Task timeout for the BTS InternalRequest                                                        | Yes      | 0h25m0s                                           |
| dataDir                  | Directory into which the input Trusted Artifact is extracted                                    | Yes      | /var/workdir/release                              |
| taskGitUrl               | Catalog repository URL for resolving the Trusted Artifact StepAction                            | No       | -                                                 |
| taskGitRevision          | Catalog revision for resolving the Trusted Artifact StepAction                                  | No       | -                                                 |
| signingRepo              | Repository containing the internal BTS pipeline and worker task                                 | Yes      | https://gitlab.cee.redhat.com/signing/signing.git |
| signingRevision          | Revision of the internal BTS pipeline and worker task                                           | Yes      | 84231832bc1bbeb7d806d332ce2d11b8cec5b59c          |
| trustedArtifactsDebug    | Non-empty value enables Trusted Artifact debug logging                                          | Yes      | ""                                                |
| orasOptions              | Additional options for extracting the input Trusted Artifact                                    | Yes      | ""                                                |
| caTrustConfigMapName     | ConfigMap containing the trusted CA bundle                                                      | Yes      | trusted-ca                                        |
| caTrustConfigMapKey      | CA bundle entry in the trusted CA ConfigMap                                                     | Yes      | ca-bundle.crt                                     |
| caCertPath               | Path to the mounted CA bundle for registry TLS verification                                     | Yes      | /mnt/trusted-ca/ca-bundle.crt                     |
