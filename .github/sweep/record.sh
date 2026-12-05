#!/usr/bin/env bash
# record.sh <platform> <work directory>
#
# Writes the record of one sweep.
#
# The work directory holds heads.json, plan.json, the results-*.jsonl and timing-*.json of the parts, and a
# checkout of the branch `sweeps` in ./sweeps. The record is records/<platform>/<time>-<run>.json on that
# branch; state/<platform>.json there holds the heads of the last sweep and each repository's last green commit.
# No issue is kept for a red repository: post.sh posts the record to rule.codes, which answers what is red.
#
# Environment: GH_TOKEN, GITHUB_REPOSITORY, GITHUB_SERVER_URL, GITHUB_RUN_ID, TOOL_SHA, STARTED (the sweep's
# start, UTC). The toolchain is each part's toolchain-*.json: the line `swift --version` printed, and the image or
# runner it ran on. The times of the run's jobs are read from GitHub: when each was queued, started and completed.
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
# repositories change the state. It leaves the heads of the last complete sweep in the state, so the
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

# The toolchain: the first part's that names one.
cat toolchain-*.json 2>/dev/null | jq -s '.' > toolchains.json || echo '[]' > toolchains.json
swift=$(jq -r 'map(.swift | select(. != null and . != "")) | first // ""' toolchains.json)
image=$(jq -r 'map(.image | select(. != null and . != "")) | first // ""' toolchains.json)
# Each job of the run, with its matrix value as `part` when its name ends in one: "sweep / Part (linux-1)".
gh api "repos/$repo/actions/runs/$GITHUB_RUN_ID/jobs?per_page=100" --paginate \
  --jq '.jobs[] | {name, queued: .created_at, started: .started_at, completed: .completed_at, conclusion, runner: .runner_name}' \
  2> jobs.err | jq -s '[.[] | . + {part: (.name | capture("\\((?<p>[^(),]+)\\)$").p // null)}]' > jobs.json \
  || { echo "::warning::the run's jobs could not be read: $(head -c 300 jobs.err)"; echo '[]' > jobs.json; }

jq -n \
  --arg platform "$platform" --arg run "$run_url" --arg started "$STARTED" --arg finished "$(date -u +%FT%TZ)" \
  --arg tool "${TOOL_SHA:-}" --arg swift "$swift" --arg image "$image" --slurpfile jobs jobs.json \
  --slurpfile heads heads.json --slurpfile results final.json --slurpfile plan plan.json \
  --argjson partial "$partial" \
  '{platform: $platform, run: $run, started: $started, finished: $finished, partial: $partial,
    rule: $tool, swift: $swift, image: $image, jobs: $jobs[0],
    counts: ($results[0] | group_by(.state) | map({key: .[0].state, value: length}) | from_entries),
    heads: ($heads[0] | map({key: .name, value: .sha}) | from_entries),
    parts: [$plan[0].parts[] | {id, tested: (.tested | length), members: (.members | length), files}],
    results: $results[0]}' > "sweeps/$file"
# The timings, and the times of the part's job, are joined by part.
jq --slurpfile timing <(cat timing-*.json 2>/dev/null || true) \
  '.jobs as $jobs | .parts |= map(.id as $id | (. + (($timing | map(select(.part == $id)) | .[0]) // {}))
    + (($jobs | map(select(.part == $id)) | .[0] // {}) | {queued, started, completed, conclusion}) | del(.part))' \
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
  --arg started "$STARTED" --argjson partial "$partial" --arg linter "${TOOL_SHA:-}" '
  (if $partial then . else
    .heads = ($heads[0] | map({key: .name, value: .sha}) | from_entries) | .started = $started end)
  | .record = $file
  | reduce ($results[0][] | select(.state == "green")) as $r (.;
      .green[$r.name] = {sha: $r.sha, run: $run})
  # Every repository the lint read, measured or not, with the commit of rule that linted it: it is owed again when
  # its head moves, when rule moves, or with `relint`.
  | reduce ($lint[0][]) as $l (.; .lint[$l.name] = "\($l.sha) \($linter)")' "$state" > state.tmp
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
