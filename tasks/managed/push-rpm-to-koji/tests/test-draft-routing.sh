#!/usr/bin/env bash
set -euo pipefail

task_file="$(dirname "${BASH_SOURCE[0]}")/../push-rpm-to-koji.yaml"
script="$(yq -r '.spec.steps[] | select(.name == "push-rpm-to-koji") | .script' "$task_file")"
eval "$(sed -n '/^get_dest_tag() {$/,/^}$/p; /^resolve_import_tag() {$/,/^}$/p' <<< "$script")"

koji-cmd() {
    case "$4 $5" in
        "getBuildTarget rhel-10.3-z-candidate") echo '{"dest_tag_name":"rhel-10.3-z-gate"}' ;;
        "getBuildTarget rhel-10.3-z-draft") printf '%s\n' "$draft_target_response" ;;
        "getBuildTarget test-sidetag") echo '{"dest_tag_name":"test-sidetag"}' ;;
        "getTag rhel-10.3-z-gate") echo '{"name":"rhel-10.3-z-gate","extra":{}}' ;;
        "getTag rhel-10.3-z-draft") printf '%s\n' "$draft_tag_response" ;;
        "getTag test-sidetag") echo '{"name":"test-sidetag","extra":{"sidetag":true}}' ;;
        *) printf 'Unexpected Koji call: %s\n' "$*" >&2; return 1 ;;
    esac
}

assert_tag() {
    local result
    result="$(resolve_import_tag "$1" "$2")"
    if [[ "$result" != "$3" ]]; then
        printf 'Expected %s for %s (draft=%s), got %s\n' "$3" "$1" "$2" "$result" >&2
        exit 1
    fi
}

assert_no_draft_route() {
    local result
    if result="$(resolve_import_tag rhel-10.3-z-candidate true 2>/dev/null)" || [[ -n "$result" ]]; then
        printf 'Expected draft routing to fail without returning a tag; got %s\n' "$result" >&2
        exit 1
    fi
}

draft_target_response='{"dest_tag_name":"rhel-10.3-z-draft"}'
draft_tag_response='{"name":"rhel-10.3-z-draft","extra":{}}'
assert_tag rhel-10.3-z-candidate true rhel-10.3-z-draft
assert_tag rhel-10.3-z-candidate false rhel-10.3-z-gate
assert_tag rhel-10.3-z-draft true rhel-10.3-z-draft
assert_tag test-sidetag true test-sidetag

draft_tag_response=null
assert_no_draft_route
draft_target_response='{"dest_tag_name":"rhel-10.3-z-gate"}'
assert_no_draft_route
draft_target_response=null
assert_no_draft_route

printf 'Draft routing tests passed.\n'
