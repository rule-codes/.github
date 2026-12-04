#!/usr/bin/env bash
# record.sh <platform> <work directory>
#
# Writes the record of one sweep and keeps one issue for each red repository.
#
# The work directory holds heads.json, plan.json, the results-*.jsonl and timing-*.json of the parts, and a
# checkout of the branch `sweeps` in ./sweeps. The record is records/<platform>/<time>-<run>.json on that
# branch; state/<platform>.json there holds the heads of the last sweep and each repository's last green commit.
# An issue is titled "<repository> is red on <Platform>" and labelled "sweep: <platform>". A red repository's
# issue is opened or brought up to date; a green repository's open issue is closed. A repository that was not
# run, not built or excepted leaves its issue as it is.
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SERVER_URL, GITHUB_RUN_ID, TOOL_SHA, SWIFT_VERSION_LINE,
# STARTED (the sweep's start, UTC), SWEEP_RECORD ("false" writes the record file but touches no issue).
#
# GAP(rule-codes/rule#11): the engine does not yet write a record per member; this script does.
set -euo pipefail

platform=$1
work=$(cd "$2" && pwd)
cd "$work"
Platform=$platform
[ "$platform" = linux ] && Platform=Linux
[ "$platform" = macos ] && Platform=macOS
[ "$platform" = windows ] && Platform=Windows
[ "$platform" = embedded ] && Platform=Embedded
[ "$platform" = linux-release ] && Platform="Linux (release)"
[ "$platform" = linux-default ] && Platform="Linux (default traits)"
repo=$GITHUB_REPOSITORY
run_url="$GITHUB_SERVER_URL/$repo/actions/runs/$GITHUB_RUN_ID"
stamp=$(date -u +%Y-%m-%dT%H%M%SZ)
# A sweep of some repositories only (SWEEP_PROBE=true) is recorded apart and does not change the state.
kind=$platform
[ "${SWEEP_PROBE:-false}" = "true" ] && kind="$platform-probe"
# A sweep in which a part was cancelled or got no runner keeps what its other parts found: their green and red
# repositories change the state and the issues. It leaves the heads of the last complete sweep in the state, so the
# next sweep does not end early, and its record says partial.
partial=${SWEEP_PARTIAL:-false}
file="records/$kind/$stamp-$GITHUB_RUN_ID.json"

cat results-*.jsonl 2>/dev/null | jq -s '.' > results.json || echo '[]' > results.json
# A repository the plan tested and no part reported on was not run: its part ended or was cancelled.
jq -s '
  .[0] as $plan | .[1] as $results
  | ($results | map({key: .name, value: .}) | from_entries) as $by
  | [$plan.parts[] | .id as $part | .tested[]
      | $by[.] // {name: ., state: "notrun", detail: "its part (\($part)) ended without a result", part: $part}]
  | sort_by(.name)' plan.json results.json > final.json

mkdir -p "sweeps/records/$kind" sweeps/state
state="sweeps/state/$platform.json"
[ -f "$state" ] || echo '{"heads": {}, "green": {}}' > "$state"

jq -n \
  --arg platform "$platform" --arg run "$run_url" --arg started "$STARTED" --arg finished "$(date -u +%FT%TZ)" \
  --arg tool "${TOOL_SHA:-}" --arg swift "${SWIFT_VERSION_LINE:-}" \
  --slurpfile heads heads.json --slurpfile results final.json --slurpfile plan plan.json \
  --argjson partial "$partial" \
  '{platform: $platform, run: $run, started: $started, finished: $finished, partial: $partial,
    rule: $tool, swift: $swift,
    counts: ($results[0] | group_by(.state) | map({key: .[0].state, value: length}) | from_entries),
    heads: ($heads[0] | map({key: .name, value: .sha}) | from_entries),
    parts: [$plan[0].parts[] | {id, tested: (.tested | length), members: (.members | length), files}],
    results: $results[0]}' > "sweeps/$file"
# The timings are joined by part.
jq --slurpfile timing <(cat timing-*.json 2>/dev/null || true) \
  '.parts |= map(.id as $id | (. + (($timing | map(select(.part == $id)) | .[0]) // {})) | del(.part))' \
  "sweeps/$file" > record.tmp && mv record.tmp "sweeps/$file"

# The lint of the repositories whose head moved: each one's counts. A finding never makes a repository red.
cat lint-*.jsonl 2>/dev/null | jq -s 'sort_by(.name)' > lint-results.json || echo '[]' > lint-results.json
jq --slurpfile lint lint-results.json '
  .lint = {repositories: ($lint[0] | length), measured: ([$lint[0][] | select(.measured)] | length),
    findings: ([$lint[0][] | .findings // {} | to_entries[] | .value] | add // 0),
    package_failed: ([$lint[0][] | select(.package_status != 0)] | length), results: $lint[0]}' \
  "sweeps/$file" > record.tmp && mv record.tmp "sweeps/$file"

if [ "${SWEEP_PROBE:-false}" = "true" ]; then cp "$state" previous-state.json; else
# The state: the heads of this sweep, and each green repository's commit.
jq --slurpfile results final.json --slurpfile heads heads.json --slurpfile lint lint-results.json --arg run "$run_url" --arg file "$file" \
  --arg started "$STARTED" --argjson partial "$partial" '
  (if $partial then . else
    .heads = ($heads[0] | map({key: .name, value: .sha}) | from_entries) | .started = $started end)
  | .record = $file
  | reduce ($results[0][] | select(.state == "green")) as $r (.;
      .green[$r.name] = {sha: $r.sha, run: $run})
  # Every repository the lint read, measured or not: it is owed again when its head moves, or with `relint`.
  | reduce ($lint[0][]) as $l (.; .lint[$l.name] = $l.sha)' "$state" > state.tmp
cp "$state" previous-state.json
mv state.tmp "$state"
fi

echo "counts: $(jq -c .counts "sweeps/$file")"
{
  echo "### $Platform sweep"
  echo
  echo "| State | Repositories |"
  echo "|---|---|"
  jq -r '.counts | to_entries[] | "| \(.key) | \(.value) |"' "sweeps/$file"
  echo
  echo "Red:"
  jq -r '.[] | select(.state == "red") | "- `\(.name)`: \(.detail | .[0:300])"' final.json
} >> "${GITHUB_STEP_SUMMARY:-/dev/null}"

[ "${SWEEP_RECORD:-true}" = "true" ] || exit 0

# ---- issues

label="sweep: $platform"
gh label create "$label" -R "$repo" --color B60205 --description "Red in the $Platform sweep of the fleet" 2>/dev/null || true
gh issue list -R "$repo" --label "$label" --state open --limit 1000 --json number,title > open.json

blob="$GITHUB_SERVER_URL/$repo/blob/sweeps/$file"
jq -c '.[] | select(.state == "red" or .state == "green")' final.json | while read -r r; do
  name=$(jq -r .name <<<"$r")
  state=$(jq -r .state <<<"$r")
  sha=$(jq -r .sha <<<"$r")
  title="$name is red on $Platform"
  number=$(jq -r --arg t "$title" '.[] | select(.title == $t) | .number' open.json | head -1)
  if [ "$state" = green ]; then
    if [ -n "$number" ]; then
      gh issue close "$number" -R "$repo" --comment \
        "Green again on $Platform at [\`${sha:0:7}\`](https://github.com/rule-codes/$name/commit/$sha), in the sweep $run_url ([record]($blob))." >/dev/null
      echo "closed #$number ($name)"
    fi
    continue
  fi
  detail=$(jq -r .detail <<<"$r")
  part=$(jq -r .part <<<"$r")
  green=$(jq -r --arg n "$name" '.green[$n] // empty | "[`\(.sha[0:7])`](https://github.com/rule-codes/'"$name"'/commit/\(.sha)), in the sweep \(.run)"' previous-state.json)
  [ -n "$green" ] || green="none is recorded: no earlier $Platform sweep found this repository green"
  body=$(cat <<EOF
**\`$name\`** is red on $Platform in the sweep that started at $STARTED, at commit [\`${sha:0:7}\`](https://github.com/rule-codes/$name/commit/$sha).

**First error:**

\`\`\`
$detail
\`\`\`

**Last green commit:** $green.

The sweep: $run_url (part \`$part\`; its logs are the artifact \`logs-$part\`). The record: [$file]($blob).

This issue is written by the sweep. It is brought up to date while \`$name\` is red, and closed by the first sweep that finds it green.
EOF
)
  if [ -n "$number" ]; then
    gh issue edit "$number" -R "$repo" --body "$body" >/dev/null
    echo "updated #$number ($name)"
  else
    gh issue create -R "$repo" --title "$title" --label "$label" --body "$body" >/dev/null
    echo "opened: $title"
  fi
done

# A repository that left the fleet (archived, renamed, or folded into another) is never swept green again: once
# a whole sweep's heads no longer name it, its open issue is closed. A probe or partial sweep closes none.
if [ "${SWEEP_PROBE:-false}" != "true" ] && [ "$partial" = false ]; then
  jq -r --slurpfile heads heads.json --arg suffix " is red on $Platform" '
    ($heads[0] | map(.name)) as $fleet
    | .[] | select(.title | endswith($suffix)) | (.title | rtrimstr($suffix)) as $name
    | select($fleet | index($name) | not) | "\(.number) \($name)"' open.json |
  while read -r number name; do
    gh issue close "$number" -R "$repo" --comment \
      "\`$name\` is no longer in the fleet: the sweep $run_url ([record]($blob)) no longer finds it in rule-codes." >/dev/null
    echo "closed #$number ($name: left the fleet)"
  done
fi
