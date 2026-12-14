#!/bin/bash
# Repository administration is deliberately separate from builds and installation.
set -euo pipefail
export GH_HOST=github.com
repo=repos/pakhomovld/mxswipe
name='MXSwipe main safeguards'
case "${1:-status}" in
    status) ;;
    apply)
        [ "$(gh api "$repo" --jq .permissions.admin)" = true ] || {
            echo "Admin access to pakhomovld/mxswipe is required." >&2
            exit 1
        }
        for setting in private-vulnerability-reporting immutable-releases; do
            gh api --method PUT "$repo/$setting" --silent
            echo "Enabled $setting"
        done
        existing=$(gh api --paginate "$repo/rulesets" --jq '.[].name')
        if ! grep -Fxq "$name" <<<"$existing"; then
            gh api --method POST "$repo/rulesets" --input - --jq .html_url <<'JSON'
{
  "name": "MXSwipe main safeguards",
  "target": "branch",
  "enforcement": "active",
  "conditions": {"ref_name": {"include": ["refs/heads/main"], "exclude": []}},
  "rules": [{"type": "deletion"}, {"type": "non_fast_forward"}]
}
JSON
        fi
        ;;
    *) echo "Use status or apply." >&2; exit 1 ;;
esac
for setting in private-vulnerability-reporting immutable-releases; do
    enabled=$(gh api "$repo/$setting" --jq .enabled)
    echo "$setting: $enabled"
    if [ "${1:-status}" = apply ] && [ "$enabled" != true ]; then exit 1; fi
done
active=$(gh api "$repo/rules/branches/main" --jq '.[].type')
printf 'Active main rules:\n%s\n' "$active"
if [ "${1:-status}" = apply ]; then
    for expected in deletion non_fast_forward; do
        grep -Fxq "$expected" <<<"$active" || {
            echo "Missing main rule: $expected. Review existing rulesets." >&2
            exit 1
        }
    done
fi
