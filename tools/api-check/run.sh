#!/bin/bash
# Checks Lua resources against the Day8 API before a release. See README.md next to this file.
#
#   tools/api-check/run.sh <day8-core checkout> [resources dir] [other resources dirs...]
#
# Environment:
#   D8_SPEC_REF    the day8-core ref for the current spec (default origin/main)
#   D8_STABLE_REF  the day8-core ref the resources must still run on (default v0.7.214)
#
# Only the first resources dir is reported; the others are read so that their exports and events count.
# Prints the report, then the warnings and faults with their resource names. It exits 1 when there is a fault.
#   hint:    a line ending in "(info)"; not repeated
#   fine:    a client GetEntityCoords call (implemented on clients; "in-progress" is about the server side)
#   warning: "detects X": the code looks the native up first and does without it; check that the feature
#            it guards still works without it (a waypoint button that does nothing, for example)
#   warning: "local x without a value in a for ... in loop": wrong on a Day8Core before 0.7.229 (it holds the list,
#            not nil); write "local x = nil", or raise min_core_version to 0.7.229
#   fault:   everything else
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
core=${1:?usage: run.sh <day8-core checkout> [resources dir] [other resources dirs...]}
shift
[ $# -gt 0 ] || set -- "$here/../../resources"
spec_ref=${D8_SPEC_REF:-origin/main}
stable_ref=${D8_STABLE_REF:-v0.7.214}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$core" show "$spec_ref:api/day8-api.json" > "$tmp/spec.json"
git -C "$core" show "$stable_ref:api/day8-api.json" > "$tmp/stable.json"

python3 -I "$here/d8check.py" "$tmp/spec.json" "$tmp/stable.json" "$@" | tee "$tmp/report.txt"

lines=$(awk '/^== /{r=$2" "$3} /^   /{sub(/^   /,""); print r": "$0}' "$tmp/report.txt" \
  | grep -v '(info)$' | grep -v -E ': client .*GetEntityCoords \(in-progress' || true)
warn='^[^:]+: [a-z]+ [^ ]+: (detects |local .* without a value in a for \.\.\. in loop)'
warnings=$(printf '%s\n' "$lines" | grep -E "$warn" || true)
faults=$(printf '%s\n' "$lines" | grep -v -E "$warn" | grep . || true)
if [ -n "$warnings" ]; then
  echo
  echo "api-check: warnings (a native that is looked up first, or a loop local that is wrong on an older core):"
  printf '%s\n' "$warnings"
fi
if [ -n "$faults" ]; then
  echo
  echo "api-check: $(printf '%s\n' "$faults" | wc -l) fault(s) in $1:"
  printf '%s\n' "$faults"
  exit 1
fi
echo
echo "api-check: no faults in $1 ($spec_ref, still runs on $stable_ref)"
