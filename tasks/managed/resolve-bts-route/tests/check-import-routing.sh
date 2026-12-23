#!/usr/bin/env bash
set -euo pipefail

context=${1:?Pass the isolated Kind context}
if [[ "${context}" != kind-bts-routing-* ]]; then
    printf 'Refusing to create test runs in context %s\n' "${context}" >&2
    exit 1
fi

here=$(dirname "${BASH_SOURCE[0]}")
namespace="bts-import-routing-test"
kubectl --context "${context}" create namespace "${namespace}" --dry-run=client -o yaml |
    kubectl --context "${context}" apply -f -
kube=(kubectl --context "${context}" --namespace "${namespace}")
"${kube[@]}" apply -f "${here}/import-routing.yaml"

create_run() {
    jq -n --arg name "$1" --arg route "$2" --arg signingExit "$3" \
        --arg signerOutput "${4:-signed}" '{
      apiVersion: "tekton.dev/v1", kind: "PipelineRun", metadata: {generateName: ($name + "-")},
      spec: {pipelineRef: {name: "bts-import-routing-test"},
        params: [{name: "route", value: $route}, {name: "signingExit", value: $signingExit},
          {name: "signerOutput", value: $signerOutput}]}
    }' | "${kube[@]}" create -f - -o jsonpath='{.metadata.name}'
}

assert_run() {
    local run=$1 condition=$2 tasks=$3 artifact=$4
    "${kube[@]}" wait "pipelinerun/${run}" --for="condition=Succeeded=${condition}" --timeout=150s
    "${kube[@]}" get taskruns -l "tekton.dev/pipelineRun=${run}" -o json |
        jq -e --argjson tasks "${tasks}" --arg artifact "${artifact}" '
          ([.items[].metadata.labels["tekton.dev/pipelineTask"]] | sort) == ($tasks | sort)
          and ([.items[].status.results[]? | select(.name == "consumed") | .value]
            == (if $artifact == "" then [] else [$artifact] end))
        ' >/dev/null
}

plain=$(create_run plain plain-import 0)
bts=$(create_run bts bts-import 0)
promote=$(create_run promote promote 0)
failed=$(create_run sign-failure bts-import 1)
wrong_output=$(create_run wrong-output bts-import 0 original)
denied=$(create_run denied rejected 0)

assert_run "${plain}" True '["reduce-snapshot","resolve-bts-route","import-original"]' original
assert_run "${bts}" True '["reduce-snapshot","resolve-bts-route","bts-sign","verify-bts-output","import-signed"]' signed
assert_run "${promote}" True '["reduce-snapshot","resolve-bts-route","promote"]' ""
assert_run "${failed}" False '["reduce-snapshot","resolve-bts-route","bts-sign"]' ""
assert_run "${wrong_output}" False '["reduce-snapshot","resolve-bts-route","bts-sign","verify-bts-output"]' ""
assert_run "${denied}" False '["reduce-snapshot","resolve-bts-route"]' ""
printf 'Passed plain import, BTS import, promotion, signing failure, rejected output and denied route.\n'
