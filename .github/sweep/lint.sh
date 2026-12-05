#!/usr/bin/env bash
# lint.sh <shard> <work directory> <rule binary>
#
# Lints the repositories of one shard at the sweep's heads and writes one line of JSON for each to
# <work directory>/lint-<shard>.jsonl. The work directory holds lint.json and heads.json from the heads job.
#
# Two checks run, both as advisory: the lint of the sources (`rule codes ci -- source`: swift-format, SwiftLint
# and rule's own linter) and the repository rules (`rule codes ci -- package validate`: the README and prose rules
# among them). Coen, 2 December 2026: the rules stay and run in the sweep, and they never stop a build. So a
# finding opens no issue; the record keeps each repository's counts.
set -uo pipefail

shard=$1
work=$(cd "$2" && pwd)
rule=$3
here=$(cd "$(dirname "$0")" && pwd)
cd "$work"
mkdir -p lintfleet lintlogs
out="lint-$shard.jsonl"
: > "$out"

jq -r --argjson s "$shard" '.shards[$s - 1][]' lint.json > lint-names
started=$(date +%s)
while read -r name; do
  sha=$(jq -r --arg n "$name" '.[] | select(.name == $n) | .sha' heads.json)
  if ! "$here/fetch.sh" lintfleet "$name" "$sha" 2> "lintlogs/$name.fetch.txt"; then
    jq -n -c --arg name "$name" --arg sha "$sha" '{name: $name, sha: $sha, measured: false, detail: "not fetched"}' >> "$out"
    continue
  fi
  root="$work/lintfleet/$name"
  t0=$(date +%s)
  "$rule" codes ci -- source --repository "rule-codes/$name" --revision "$sha" --root "$root" \
    --exit-policy advisory > "lintlogs/$name.source.json" 2> "lintlogs/$name.source.txt"
  source_status=$?
  "$rule" codes ci -- package validate --repository "rule-codes/$name" --root "$root" \
    > "lintlogs/$name.package.txt" 2>&1
  package_status=$?
  seconds=$(( $(date +%s) - t0 ))
  # The report on standard output holds one measurement per engine, each with a verdict whose state is clean,
  # findings or unmeasured. A tool is measured when its verdict is not unmeasured; an unmeasured tool has no count,
  # not 0. The repository is measured when every tool is, and the lint did not end with 2 (an incomplete report).
  # A tool's count is its errors and warnings; its notes are counted apart, as the ratchet counts them. Each
  # finding's rule and severity are counted for each tool.
  report="lintlogs/$name.source.json"
  if jq -e '.measurements | length > 0' "$report" > /dev/null 2>&1; then
    counted=$(jq -c '
      [.measurements[] | select(.verdict.state != "unmeasured")] as $measured
      | {findings: ($measured | group_by(.engine) | map({key: .[0].engine,
           value: ([.[].verdict.findings // [] | .[] | select(.severity != "note")] | length)}) | from_entries),
         notes: ($measured | group_by(.engine) | map({key: .[0].engine,
           value: ([.[].verdict.findings // [] | .[] | select(.severity == "note")] | length)}) | from_entries),
         rules: ([$measured[] | .engine as $tool | .verdict.findings // [] | .[]
                  | {tool: $tool, rule: (.rule.token // .identifier // "unknown"), severity: (.severity // "warning")}]
                 | group_by([.tool, .rule, .severity]) | map(.[0] + {findings: length})),
         unmeasured_tools: ([.measurements[] | select(.verdict.state == "unmeasured") | .engine] | unique)}' "$report")
    unmeasured=$(jq '.unmeasured_tools | length' <<<"$counted")
    summaries=$(jq '.measurements | length' "$report")
  else
    counted='{"findings": {}, "notes": {}, "rules": [], "unmeasured_tools": []}'; unmeasured=0; summaries=0
  fi
  findings=$(jq -c '.findings' <<<"$counted")
  jq -n -c --arg name "$name" --arg sha "$sha" --argjson source "$source_status" --argjson package "$package_status" \
    --argjson counted "$counted" --argjson unmeasured "$unmeasured" --argjson summaries "$summaries" --argjson seconds "$seconds" \
    --arg first_unmeasured "$({ jq -r -c 'first(.measurements[] | select(.verdict.state == "unmeasured") | "\(.engine): \(.verdict.reasons[0].code // "") \(.verdict.reasons[0].detail // "")") // empty' "$report" 2>/dev/null; grep -m1 . "lintlogs/$name.source.txt"; } | head -1 | cut -c1-300)" \
    --arg package_first "$(grep -m1 . "lintlogs/$name.package.txt" | cut -c1-300)" \
    '{name: $name, sha: $sha, measured: ($summaries > 0 and $unmeasured == 0 and $source != 2), source_status: $source,
      findings: $counted.findings, notes: $counted.notes, rules: $counted.rules, unmeasured_tools: $counted.unmeasured_tools,
      unmeasured: $unmeasured, first_unmeasured: $first_unmeasured,
      package_status: $package, package_first: $package_first, seconds: $seconds}' >> "$out"
  echo "$name: source $source_status, package $package_status, $(jq -c . <<<"$findings"), unmeasured $unmeasured, $seconds s"
  rm -rf "lintfleet/$name"
done < lint-names
echo "shard $shard: $(wc -l < lint-names | tr -d ' ') repositories in $(( $(date +%s) - started )) s"
