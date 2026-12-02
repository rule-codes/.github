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
  # The summary has one line for each engine: CLEAN, FINDINGS <subject> <engine> <count>, or UNMEASURED.
  findings=$(grep -E '^FINDINGS ' "lintlogs/$name.source.txt" | awk '{print $3, $NF}' \
    | jq -R -s -c 'split("\n") | map(select(length > 0) | split(" ") | {key: .[0], value: (.[1] | tonumber)})
                   | group_by(.key) | map({key: .[0].key, value: (map(.value) | add)}) | from_entries')
  [ -n "$findings" ] || findings='{}'
  unmeasured=$(grep -c -E '^UNMEASURED ' "lintlogs/$name.source.txt")
  # Measured: every engine gave its summary line (CLEAN or FINDINGS), and none said UNMEASURED.
  summaries=$(grep -c -E '^(CLEAN|FINDINGS)( |$)' "lintlogs/$name.source.txt")
  jq -n -c --arg name "$name" --arg sha "$sha" --argjson source "$source_status" --argjson package "$package_status" \
    --argjson findings "$findings" --argjson unmeasured "$unmeasured" --argjson summaries "$summaries" --argjson seconds "$seconds" \
    --arg first_unmeasured "$({ grep -m1 -E '^UNMEASURED ' || grep -m1 .; } < "lintlogs/$name.source.txt" | cut -c1-300)" \
    --arg package_first "$(grep -m1 . "lintlogs/$name.package.txt" | cut -c1-300)" \
    '{name: $name, sha: $sha, measured: ($summaries > 0 and $unmeasured == 0), source_status: $source, findings: $findings,
      unmeasured: $unmeasured, first_unmeasured: $first_unmeasured,
      package_status: $package, package_first: $package_first, seconds: $seconds}' >> "$out"
  echo "$name: source $source_status, package $package_status, $(jq -c . <<<"$findings"), unmeasured $unmeasured, $seconds s"
  rm -rf "lintfleet/$name"
done < lint-names
echo "shard $shard: $(wc -l < lint-names | tr -d ' ') repositories in $(( $(date +%s) - started )) s"
