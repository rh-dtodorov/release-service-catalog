#!/usr/bin/env bash
set -euo pipefail

context=${1:?Pass the isolated Kind context}
image=${2:?Pass the local utils image}
if [[ "${context}" != kind-bts-routing-* ]]; then
    printf 'Refusing to create test runs in context %s\n' "${context}" >&2
    exit 1
fi

here=$(dirname "${BASH_SOURCE[0]}")
namespace="bts-route-task-test"
kubectl --context "${context}" create namespace "${namespace}" --dry-run=client -o yaml |
    kubectl --context "${context}" apply -f -
kube=(kubectl --context "${context}" --namespace "${namespace}")

# Use the real resolver step. Mount explicit fixtures in place of the
# Trusted Artifact restore step; this test does not authenticate them.
yq -o=json '.' "${here}/../resolve-bts-route.yaml" |
    jq 'del(.spec.steps[0]) |
        .spec.volumes += [{"name":"fixture","configMap":{"name":"verified-facts"}}] |
        .spec.steps[0].volumeMounts += [{"name":"fixture","mountPath":"/fixtures","readOnly":true}] |
        (.spec.steps[0].env[] | select(.name == "VERIFIED_FACTS_PATH").value) =
          "/fixtures/verified-bts-facts.json" |
        .spec.steps[0].imagePullPolicy = "Never"' |
    "${kube[@]}" apply -f -

policy=$(jq -cn '{
  version:1, releases:{"rhel-10.3":{complete:true, packages:{"fwupd-efi":{
    enabled:true, repository:"https://example.test/rpms/fwupd-efi", refs:["refs/heads/rhel-10.3"],
    targets:["rhel-10.3-z-candidate"], signing_profile:"fwupd-efi-test"
  }}}}
}')
build=$(jq -cn '{
  release:"rhel-10.3", package:"fwupd-efi", repository:"https://example.test/rpms/fwupd-efi",
  ref:"refs/heads/rhel-10.3", revision:("a" * 40), bundle_digest:("sha256:" + ("b" * 64)),
  target:"rhel-10.3-z-candidate"
}')
facts=$(jq -cn --argjson build "${build}" \
    '{build:$build, deferral:{build:$build, deferred:true, recipe_digest:("sha256:" + ("c" * 64))}}')
"${kube[@]}" create configmap policy --from-literal="bts_packages.yaml=${policy}" --dry-run=client -o yaml |
    "${kube[@]}" apply -f -
"${kube[@]}" create configmap verified-facts --from-literal="verified-bts-facts.json=${facts}" --dry-run=client -o yaml |
    "${kube[@]}" apply -f -

run=$(jq -n --arg image "${image}" '{
  apiVersion:"tekton.dev/v1", kind:"TaskRun", metadata:{generateName:"resolve-bts-route-test-"},
  spec:{taskRef:{name:"resolve-bts-route"},
    params:[
      {name:"operation",value:"import"},{name:"verifiedFactsArtifact",value:"fixture-only"},
      {name:"policyConfigMap",value:"policy"},{name:"routingImage",value:$image},
      {name:"taskGitUrl",value:"fixture-only"},{name:"taskGitRevision",value:"fixture-only"}
    ]}
}' | "${kube[@]}" create -f - -o jsonpath='{.metadata.name}')
"${kube[@]}" wait "taskrun/${run}" --for=condition=Succeeded=True --timeout=120s
"${kube[@]}" get "taskrun/${run}" -o json | jq -e '
  (.status.results | map({key:.name, value:.value}) | from_entries)
  == {route:"bts-import", btsRequired:"true", signingProfile:"fwupd-efi-test"}
' >/dev/null
printf '%s: real resolver returned bts-import, true, and the fixture signing profile.\n' "${run}"
