#!/usr/bin/env bash
# harness.sh <part id> <work directory> <rule binary> <tool>
#
# The harness of rule-codes/rule#41, step B, for one part: it changes the repositories the part tests with a tool,
# builds and tests them with part.sh, lints them again, and keeps a change only when the build and tests pass, the
# count of findings fell and no rule's count rose. It writes one line of JSON for each repository to
# <work directory>/harness-<part>.jsonl, and each kept change as <work directory>/patches/<repository>.patch.
#
# Tools:
# - `fix` is `rule codes lint --fix` (step B1).
# - `uses` changes nothing: it builds the part once with deprecations as warnings and keeps every use of an old name
#   in <work directory>/uses-<platform>-<part>.txt. It is the one tool that also runs on macOS, because a use under a
#   platform's condition is seen only there.
# - `rename` applies those uses to the repositories the part tests with `rule codes rename` (step B2). It renames;
#   the count need not fall, so it is kept when the build and tests pass and no rule's count rose.
# - `retire` deletes with `rule codes retire` each forwarder that no use still names (step B2). With the uses of a
#   `uses` run of the whole fleet on every platform in <work directory>/uses, it may delete in any repository;
#   without them, only in a repository that no other repository uses, whose uses this part's build shows.
# The part's own build, which keeps warnings as errors where a package asks for it, proves each change, and for fix
# and rename SwiftPM's API digester proves that a change outside the tests leaves the public interface as it was. The work
# directory holds plan.json, heads.json and graph.json from the heads job. On Linux it runs in the lint's container
# (swift 6.4.2, whose swift-format rule's policy pins by hash). part.sh reuses a checkout that is already in
# <work directory>/fleet, so it builds the changed ones.
set -uo pipefail

part=$1
work=$(cd "$2" && pwd)
rule=$3
tool=$4
here=$(cd "$(dirname "$0")" && pwd)
cd "$work"
mkdir -p fleet logs harnesslogs patches
out="harness-$part.jsonl"
: > "$out"

jq -r --arg p "$part" '.parts[] | select(.id == $p) | .members[]' plan.json > harness-members
jq -r --arg p "$part" '.parts[] | select(.id == $p) | .tested[]' plan.json > harness-tested
sha() { jq -r --arg n "$1" '.[] | select(.name == $n) | .sha' heads.json; }

jq -r --rawfile members harness-members '
  ($members | split("\n")) as $in | .[] | select(.name as $x | $in | index($x)) | "\(.name) \(.sha)"' heads.json \
  | xargs -P 16 -n 2 "$here/fetch.sh" fleet 2> logs/harness-fetch.log

# counts <report>: the findings of a lint's report, errors and warnings only (notes are outside zero, rule#41
# decision 1), for each tool and rule, and whether every tool was measured.
counts() {
  jq -c '
    [.measurements[]? | select(.verdict.state != "unmeasured")] as $measured
    | {measured: ((.measurements | length) > 0 and ([.measurements[] | select(.verdict.state == "unmeasured")] | length) == 0),
       rules: ([$measured[] | .engine as $tool | .verdict.findings // [] | .[] | select(.severity != "note")
                | "\($tool) \(.rule.token // .identifier // "unknown")"]
               | group_by(.) | map({key: .[0], value: length}) | from_entries)}
    | .total = ([.rules[]] | add // 0)' "$1" 2>/dev/null || echo '{"measured": false, "rules": {}, "total": 0}'
}

# lint <name> <file>: the lint of a checkout as it is, with its report in <file>; the exit status of the lint.
lint() {
  (cd "fleet/$1" && "$rule" codes lint --report "$work/$2" > "$work/harnesslogs/$1.$(basename "$2" .json).txt" 2>&1)
}

platform=${SWEEP_PLATFORM:-linux}
fleetwide=false
[ -d uses ] && ls uses/*.txt > /dev/null 2>&1 && fleetwide=true

if [ "$tool" = retire ] || [ "$tool" = rename ] || [ "$tool" = uses ]; then
  # One build of the part that reports every use of an old name: the tested repositories with their tests.
  args=()
  while read -r n; do
    [ -d "fleet/$n/.git" ] || continue
    args+=("fleet/$n")
    grep -qxF "$n" harness-tested || args+=(--without-tests "$n")
  done < harness-members
  for n in ${SWEEP_UNTESTED:-}; do grep -qxF "$n" harness-members && args+=(--without-tests "$n"); done
  for n in ${SWEEP_UNTRAITED:-}; do grep -qxF "$n" harness-members && args+=(--without-traits "$n"); done
  "$rule" codes compose "${args[@]}" --deprecations-as-warnings --build --platform "$platform" --into deprecations \
    > harnesslogs/deprecations.txt 2>&1 || true
  # Only the lines that name a use, with the path from the repository's name on, so that the uses of one platform's
  # build apply to another's checkouts.
  { cat harnesslogs/deprecations.txt; cat deprecations/logs/* 2> /dev/null; } \
    | grep -E "is deprecated|has been renamed|has been replaced" | sed "s#^.*/fleet/#$work/fleet/#" | sort -u > harnesslogs/uses.txt
  echo "uses of old names: $(wc -l < harnesslogs/uses.txt | tr -d ' ')"
  rm -rf deprecations
  if [ "$tool" = uses ]; then
    sed "s#^$work/fleet/##" harnesslogs/uses.txt > "uses-$platform-$part.txt"
    exit 0
  fi
  # The uses of the whole fleet, as `uses` runs recorded them, with paths into this part's checkouts.
  if [ "$fleetwide" = true ]; then
    cat uses/*.txt | sed "s#^#$work/fleet/#" >> harnesslogs/uses.txt
  fi
fi

while read -r name; do
  dir="fleet/$name"
  [ -d "$dir/.git" ] || continue
  # rule reads the repository from origin's URL; fetch.sh fetches by URL and names no remote.
  git -C "$dir" remote add origin "https://github.com/rule-codes/$name" 2> /dev/null || true
  git -C "$dir" config user.name "rule-codes harness"
  git -C "$dir" config user.email "harness@rule.codes"
  # A part builds the repositories it tests and those below them, not those that use them: its warnings show
  # every use of a forwarder only in a repository that no other repository of the fleet uses.
  if [ "$tool" = retire ] && [ "$fleetwide" = false ] && jq -e --arg n "$name" 'any(.[]; .deps | index($n))' graph.json > /dev/null; then
    echo "$name" >> harness-refused
    continue
  fi
  lint "$name" "harnesslogs/$name.before.json"; before_status=$?
  case "$tool" in
    fix)
      (cd "$dir" && "$rule" codes lint --fix > "$work/harnesslogs/$name.fix.txt" 2>&1) ;;
    rename)
      "$rule" codes rename --log harnesslogs/uses.txt "$dir" > "harnesslogs/$name.rename.txt" 2>&1
      tail -1 "harnesslogs/$name.rename.txt" ;;
    retire)
      "$rule" codes rename --log harnesslogs/uses.txt "$dir" > "harnesslogs/$name.rename.txt" 2>&1
      "$rule" codes retire --log harnesslogs/uses.txt --renamed "harnesslogs/$name.rename.txt" "$dir" \
        > "harnesslogs/$name.retire.txt" 2>&1
      tail -1 "harnesslogs/$name.rename.txt"; tail -1 "harnesslogs/$name.retire.txt" ;;
    *)
      echo "unknown tool $tool" >&2; exit 2 ;;
  esac
  git -C "$dir" add -A
  if git -C "$dir" diff --cached --quiet; then
    echo "$name" >> harness-unchanged
    after_status=$before_status
    cp "harnesslogs/$name.before.json" "harnesslogs/$name.after.json" 2> /dev/null || true
  else
    git -C "$dir" diff --cached --binary > "patches/$name.patch"
    lint "$name" "harnesslogs/$name.after.json"; after_status=$?
    # A change outside the tests may change what other packages see, which a part's build of the repositories
    # below does not show (rule-codes/tagged lost a conformance so). SwiftPM's API digester compares the public
    # interface with the head's; retire is left out, because deleting forwarders changes it on purpose.
    if [ "$tool" != retire ] && git -C "$dir" diff --cached --name-only | grep -qv '^Tests/'; then
      # The head is read here: inside the subshell below, heads.json is not in the working directory.
      head=$(sha "$name")
      if (cd "$dir" && swift package diagnose-api-breaking-changes "$head" > "$work/harnesslogs/$name.api.txt" 2>&1); then
        echo same > "harnesslogs/$name.api"
      elif grep -q "breaking change" "harnesslogs/$name.api.txt"; then
        echo "changed: $(grep -m1 'API breakage:' "harnesslogs/$name.api.txt" | sed 's/.*API breakage: //' | cut -c1-200)" > "harnesslogs/$name.api"
      else
        echo "not compared: $(grep -m1 'error:' "harnesslogs/$name.api.txt" | cut -c1-200)" > "harnesslogs/$name.api"
      fi
      (cd "$dir" && rm -rf .build)
    fi
  fi
  jq -n -c --arg name "$name" --argjson b "$(counts "harnesslogs/$name.before.json")" \
    --argjson a "$(counts "harnesslogs/$name.after.json")" --argjson bs "$before_status" --argjson as "$after_status" \
    '{name: $name, before: ($b + {status: $bs}), after: ($a + {status: $as})}' > "harnesslogs/$name.counts.json"
  echo "$name: $(jq -c '{before: .before.total, after: .after.total}' "harnesslogs/$name.counts.json")"
done < harness-tested

# The build and the tests: part.sh with the changed checkouts, one result for each repository the part tests.
"$here/part.sh" "$part" "$work" "$rule"

# Deleting or renaming a declaration can leave a `public import` that no public declaration uses, which the
# compiler refuses (#UnusedImportAccess) and no tool sees before it compiles. A changed repository whose only errors
# are of that kind gets each such import lowered to a plain `import`, and the part is built once more.
if [ "$tool" != fix ]; then
  lowered=""
  while read -r name; do
    [ -f "patches/$name.patch" ] || continue
    [ "$(jq -r --arg n "$name" 'select(.name == $n) | .state' results.jsonl | head -1)" = red ] || continue
    errors=$(cat logs/*.log 2> /dev/null | perl -pe 's/\e\[[0-9;]*m//g' \
      | grep -oE "/fleet/$name/[^:]+\.swift:[0-9]+:[0-9]+: error: .*" | sort -u)
    [ -n "$errors" ] && ! grep -qv 'UnusedImportAccess' <<< "$errors" || continue
    while IFS=: read -r file line _; do
      sed -i.bak -E "${line}s/^([[:space:]]*)public import /\1import /" "fleet/${file#/fleet/}" && rm -f "fleet/${file#/fleet/}.bak"
    done <<< "$errors"
    git -C "fleet/$name" add -A
    git -C "fleet/$name" diff --cached --binary > "patches/$name.patch"
    lint "$name" "harnesslogs/$name.after.json"; after_status=$?
    jq -c --argjson a "$(counts "harnesslogs/$name.after.json")" --argjson as "$after_status" \
      '.after = ($a + {status: $as})' "harnesslogs/$name.counts.json" > "harnesslogs/$name.counts.tmp" \
      && mv "harnesslogs/$name.counts.tmp" "harnesslogs/$name.counts.json"
    lowered="$lowered $name"
  done < harness-tested
  if [ -n "$lowered" ]; then
    echo "imports lowered in:$lowered; the part is built again"
    # The first build's logs go, so that the second's are read alone; its build products stay, so it builds less.
    rm -rf logs
    "$here/part.sh" "$part" "$work" "$rule"
  fi
fi

touch harness-unchanged
while read -r name; do
  counted="harnesslogs/$name.counts.json"
  result=$(jq -c --arg n "$name" 'select(.name == $n)' results.jsonl | head -1)
  [ -n "$result" ] || result='{"state": "notrun", "detail": "part.sh gave no result"}'
  [ -f "$counted" ] || counted=/dev/null
  changed=false; [ -f "patches/$name.patch" ] && changed=true
  refused=false; grep -qxF "$name" harness-refused 2> /dev/null && refused=true
  api=$(cat "harnesslogs/$name.api" 2> /dev/null || echo "")
  jq -n -c --arg name "$name" --arg sha "$(sha "$name")" --arg tool "$tool" --arg part "$part" \
    --argjson changed "$changed" --argjson refused "$refused" --arg api "$api" --argjson result "$result" --slurpfile counts "$counted" '
    ($counts[0] // {before: {measured: false, rules: {}, total: 0, status: 2}, after: {measured: false, rules: {}, total: 0, status: 2}}) as $c
    | ([$c.after.rules | to_entries[] | select(.value > ($c.before.rules[.key] // 0)) | .key]) as $rose
    | (if $refused then {verdict: "unchanged", reason: "other repositories use it; retire needs the uses of the whole fleet"}
       elif ($changed | not) then {verdict: "unchanged", reason: "the tool changed nothing"}
       elif ($c.before.measured and $c.after.measured | not) then {verdict: "discarded", reason: "a lint was not measured"}
       elif ($api | startswith("changed")) then {verdict: "discarded", reason: "the public interface \($api)"}
       elif ($api | startswith("not compared")) then {verdict: "discarded", reason: "the public interface was \($api)"}
       elif ($result.state != "green" and $result.state != "excepted") then {verdict: "discarded", reason: "\($result.state): \($result.detail[0:300])"}
       elif ($rose | length) > 0 then {verdict: "discarded", reason: "a rule rose: \($rose | join(", "))"}
       elif $c.after.total >= $c.before.total and $tool != "rename" then {verdict: "discarded", reason: "the count did not fall"}
       else {verdict: "kept", reason: (if $result.state == "excepted" then "built; its tests are an exception of the platform" else "built and tested" end)} end) as $v
    | {name: $name, sha: $sha, tool: $tool, part: $part, verdict: $v.verdict, reason: $v.reason,
       before: $c.before.total, after: (if $v.verdict == "kept" then $c.after.total else $c.before.total end),
       tried: $c.after.total, state: $result.state, rose: $rose, api: $api,
       rules_before: $c.before.rules, rules_after: (if $v.verdict == "kept" then $c.after.rules else $c.before.rules end)}' >> "$out"
  verdict=$(tail -1 "$out" | jq -r .verdict)
  [ "$verdict" = kept ] || rm -f "patches/$name.patch"
done < harness-tested
jq -r '"\(.verdict)\t\(.name)\t\(.before) -> \(.after)\t\(.reason)"' "$out" | sort
