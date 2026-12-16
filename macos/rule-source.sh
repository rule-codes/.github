#!/bin/bash
# The rule.codes source lint (`rule codes ci -- source`, strict) on one public package:
#
#   macos/rule-source.sh <rule> <work folder>      with ONLY="owner/repo", "owner/repo@<branch, tag or commit>" or "owner/repo <ref>"
#
# Leaves report.json and stderr.txt in <work folder>/out. Exit: the lint's own (0 clean, 1 findings, 2 unmeasured).
set -uo pipefail
B=$1 W=$2; read -r value ref <<< "$ONLY"; [ -z "$ref" ] || value="$value@$ref"; repo=${value%%@*}
[ -n "$repo" ] || { echo "rule-source needs only=owner/repo[@ref]"; exit 2; }
S="$W/src/${repo#*/}"; mkdir -p "$W/out"
"$(dirname "$0")/clone.sh" "$value" "$S" || exit 2
rev=$(git -C "$S" rev-parse HEAD)
xcode="$(dirname "$(dirname "$(xcode-select -p)")")"; echo "xcode: $xcode"
"$B" codes ci -- source --exit-policy strict --repository "$repo" --revision "$rev" --root "$S" \
  --xcode-application "$xcode" > "$W/out/report.json" 2> "$W/out/stderr.txt"
st=$?; cat "$W/out/stderr.txt"; echo "rule codes ci source exit $st"; exit $st
