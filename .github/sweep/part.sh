#!/usr/bin/env bash
# part.sh <part id> <work directory> <rule binary>
#
# Builds and tests one part of a sweep with `rule codes compose`, and writes one line of JSON for each repository
# the part tests to <work directory>/results.jsonl: its name, commit, state and first error.
#
# The work directory holds plan.json, heads.json and graph.json from the plan job. The environment names the
# platform's exceptions: SWEEP_UNTESTED and SWEEP_UNTRAITED (repositories, separated by spaces). It runs on bash
# 3.2 (macOS), so it uses files where bash 4 would use associative arrays.
#
# States: green (builds, and its tests pass or it has none), red (its sources or its tests do not compile, or a
# test fails), excepted (an exception of the platform leaves its tests out), notbuilt (a repository it depends
# on does not compile), notrun (the part ended before its tests ran).
#
# GAP(rule-codes/rule#11): the engine does not yet leave out a member that does not compile, or write a record per
# member; the rounds below do both from the compiler's messages.
set -uo pipefail

part=$1
work=$(cd "$2" && pwd)
rule=$3
here=$(cd "$(dirname "$0")" && pwd)
cd "$work"
mkdir -p fleet logs state
: > results.jsonl
: > state/untested
: > state/removed
: > state/done

rounds=${SWEEP_ROUNDS:-16}
# The part's own deadline, before the job's time limit: a repository whose tests would run alone after it is notrun.
deadline=$(( $(date +%s) + ${SWEEP_DEADLINE:-18000} ))
platform=${SWEEP_PLATFORM:-unknown}
configuration=${SWEEP_CONFIGURATION:-debug}

jq -r --arg p "$part" '.parts[] | select(.id == $p) | .members[]' plan.json > state/members
jq -r --arg p "$part" '.parts[] | select(.id == $p) | .tested[]' plan.json > state/tested
# A repository whose .github/metadata.yaml names `platforms:` without this platform is built where others need it,
# and its tests are left out: the same rule as the daily sweep's.
os=apple
case "$platform" in linux*) os=linux;; esac
jq -r --arg os "$os" '.[] | select(.platforms != "" and ((.platforms | split(",") | index($os)) | not)) | .name' \
  graph.json > state/offplatform

sha() { jq -r --arg n "$1" '.[] | select(.name == $n) | .sha' heads.json; }
has() { grep -qxF "$2" "state/$1"; }

# say <name> <state> <detail> [tests]: one result, once per repository.
say() {
  has done "$1" && return 0
  has tested "$1" || return 0
  echo "$1" >> state/done
  jq -n -c --arg name "$1" --arg sha "$(sha "$1")" --arg state "$2" --arg detail "$3" \
    --arg tests "${4:-}" --arg part "$part" --arg platform "$platform" \
    '{name: $name, sha: $sha, state: $state, detail: $detail, part: $part, platform: $platform,
      tests: (if $tests == "" then null else ($tests | tonumber) end)}' >> results.jsonl
}

# The repositories of this part that depend on $1, directly or not.
dependents() {
  jq -r --arg n "$1" --rawfile members state/members '
    ($members | split("\n") | map(select(length > 0))) as $in
    | map(select(.name as $x | $in | index($x))) as $g
    | {found: {}, queue: [$n]}
    | until(.queue | length == 0;
        .queue[0] as $x
        | .queue |= .[1:]
        | reduce ($g[] | select(.deps | index($x)) | .name) as $d (.;
            if .found[$d] then . else .found[$d] = true | .queue += [$d] end))
    | .found | keys[]' graph.json
}

# remove <name> <why>: the repository leaves the part, with every repository that depends on it.
remove() {
  has removed "$1" || echo "$1" >> state/removed
  for d in $(dependents "$1"); do
    has removed "$d" || echo "$d" >> state/removed
    say "$d" notbuilt "it depends on $1: $2"
  done
}

# notrun <reason>: every repository of the part without a result gets the state notrun.
notrun() {
  while read -r n; do say "$n" notrun "$1"; done < state/tested
}

# ---- fetch

jq -r --rawfile members state/members '
  ($members | split("\n")) as $in | .[] | select(.name as $x | $in | index($x)) | "\(.name) \(.sha)"' heads.json \
  | xargs -P 16 -n 2 "$here/fetch.sh" fleet 2> logs/fetch.log
# A repository that cannot be fetched (it left the organization or became private after the heads were read)
# leaves the part with everything that depends on it; the rest of the part goes on.
while read -r n; do
  [ -d "fleet/$n/.git" ] && continue
  echo "fetch failed: $n"
  say "$n" notrun "its checkout could not be fetched at the sweep's head"
  remove "$n" "its checkout could not be fetched"
done < state/members

# ---- build, in rounds: each round leaves out what did not compile in the round before

started=$(date +%s)
built=no
round=0
folds=0
while [ $round -lt $rounds ]; do
  round=$((round + 1))
  args=()
  while read -r n; do
    has removed "$n" && continue
    args+=("fleet/$n")
    if ! has tested "$n" || has untested "$n" || has offplatform "$n"; then args+=(--without-tests "$n"); fi
  done < state/members
  for n in ${SWEEP_UNTESTED:-}; do has members "$n" && args+=(--without-tests "$n"); done
  for n in ${SWEEP_UNTRAITED:-}; do has members "$n" && args+=(--without-traits "$n"); done
  # The daily build with default traits gives each repository the traits a consumer that asks for none gets.
  [ "${SWEEP_TRAITS:-declared}" = default ] && args+=(--default-traits)

  echo "::group::round $round: compose"
  if ! "$rule" codes compose "${args[@]}" --into composed > "logs/compose-$round.log" 2>&1; then
    cat "logs/compose-$round.log"
    echo "::endgroup::"
    # Two repositories that declare one target: while the overhaul folds a package into another, both are public
    # for a while. The folded one leaves, with every repository that still depends on it; it is the one whose
    # name begins the target's name (`predecessor` for "Predecessor Test Support"), or else the later name. All
    # conflicts of one compose leave together, and this costs no round.
    conflicts=$(grep -o '[a-z0-9._-]* and [a-z0-9._-]* both declare the target "[^"]*"' "logs/compose-$round.log")
    if [ -n "$conflicts" ]; then
      folds=$((folds + 1))
      [ $folds -le 20 ] && round=$((round - 1))
      echo "$conflicts" | while read -r a _ b _ _ _ _ target; do
        slug=$(echo "$target" | tr -d '"' | tr 'A-Z ' 'a-z-')
        # One name the other's plus a suffix (`bit`, `bit-pattern`): the longer one folds into the shorter.
        best=""
        case "$b" in "$a"-*) best=$b;; esac
        case "$a" in "$b"-*) best=$a;; esac
        if [ -z "$best" ]; then
          for n in "$a" "$b"; do
            case "$slug" in "$n"|"$n"-*) [ ${#n} -gt ${#best} ] && best=$n;; esac
          done
        fi
        folded=${best:-$b}
        kept=$a; [ "$folded" = "$a" ] && kept=$b
        echo "$folded $kept $target"
      done | sort -u -k1,1 > "logs/folds-$round.txt"
      while read -r folded kept target; do
        has removed "$folded" && continue
        say "$folded" excepted "$kept also declares its target $target: a fold in progress; $folded is left out"
        remove "$folded" "$folded is folded into $kept"
      done < "logs/folds-$round.txt"
      continue
    fi
    notrun "rule codes compose failed: $(grep -m1 . "logs/compose-$round.log")"
    exit 0
  fi
  tail -3 "logs/compose-$round.log"
  echo "::endgroup::"

  echo "::group::round $round: build"
  round_started=$(date +%s)
  # Tests use `@testable import`, which a release build allows only with -enable-testing.
  testing=(); [ "$configuration" = release ] && testing=(-Xswiftc -enable-testing)
  (cd composed && swift build --build-tests -c "$configuration" "${testing[@]+"${testing[@]}"}" ${SWEEP_JOBS:+-j $SWEEP_JOBS}) \
    > "logs/build-$round.log" 2>&1
  status=$?
  echo "round $round: exit $status after $(( $(date +%s) - round_started )) s"
  tail -5 "logs/build-$round.log"
  echo "::endgroup::"
  if [ $status -eq 0 ]; then built=yes; break; fi

  # Each repository whose files the compiler names in an error: its first error, and whether it is in its
  # sources or its tests. The paths run through the composition's packages or the checkouts.
  # The compiler colours its messages and links its diagnostic groups; both are taken out first. A path may hold
  # spaces.
  perl -pe 's/\e\[[0-9;]*m//g; s/\e\]8;;.*?\e\\//g' "logs/build-$round.log" \
    | grep -E '^/.+:[0-9]+:[0-9]+: error: ' \
    | sed -E -n 's#^/[^:]*/(packages|fleet)/([^/]+)/([^/]+)/[^:]*(:.*)$#\2 \3 &#p' > "logs/errors-$round.txt"
  if [ ! -s "logs/errors-$round.txt" ]; then
    if [ $status -eq 137 ] || grep -q -i -E 'killed|out of memory|signal 9' "logs/build-$round.log"; then
      notrun "the build ran out of memory (round $round)"
    else
      notrun "the build failed without an error in a repository's files: $(grep -m1 -E 'error' "logs/build-$round.log")"
    fi
    exit 0
  fi
  for n in $(awk '{print $1}' "logs/errors-$round.txt" | sort -u); do
    where=$(awk -v n="$n" '$1 == n {print $2; exit}' "logs/errors-$round.txt")
    first=$(awk -v n="$n" '$1 == n {$1 = ""; $2 = ""; sub(/^  /, ""); print; exit}' "logs/errors-$round.txt" \
      | sed -E 's#^/[^:]*/(packages|fleet)/##')
    if [ "$where" = "Tests" ] && ! has untested "$n"; then
      echo "$n" >> state/untested
      say "$n" red "its tests do not compile: $first"
    else
      say "$n" red "its sources do not compile: $first"
      remove "$n" "its sources do not compile here: $first"
    fi
  done
done
build_seconds=$(( $(date +%s) - started ))
echo "build: $built after $round rounds, $build_seconds s"

if [ $built != yes ]; then
  notrun "the build did not succeed in $rounds rounds"
  exit 0
fi

# ---- test: one run for each chunk of about 25 repositories, read per test module from its xUnit report; a
# repository whose tests failed there, or gave no result, runs again alone, and that run decides. A start of `swift
# test` costs about 10 s in a large composition, so one start per repository cost most of a part's test time; a
# test that never ends costs only its own chunk.

c99() { echo "$1" | sed 's/[^A-Za-z0-9_]/_/g'; }

(cd composed && swift test --skip-build -c "$configuration" --list-tests) > logs/list.txt 2> logs/list.err
sed -E -n 's/^([A-Za-z0-9_]+)\..*/\1/p' logs/list.txt | sort -u > state/modules

# The test modules of each repository still to test, as "<repository> <module>|<module>".
: > state/modmap
while read -r n; do
  has done "$n" && continue
  has removed "$n" && continue
  if has offplatform "$n"; then
    say "$n" excepted "its .github/metadata.yaml names platforms: $(jq -r --arg n "$n" '.[] | select(.name == $n) | .platforms' graph.json), not $os"
    continue
  fi
  case " ${SWEEP_UNTESTED:-} " in *" $n "*)
    say "$n" excepted "an exception of this platform leaves its tests out"; continue;;
  esac
  modules=""
  for t in fleet/"$n"/Tests/*/; do
    [ -d "$t" ] || continue
    m=$(c99 "$(basename "$t")")
    grep -qxF "$m" state/modules && modules="$modules${modules:+|}$m"
  done
  if [ -z "$modules" ]; then
    say "$n" green "it builds; no test of it was found"
    continue
  fi
  echo "$n $modules" >> state/modmap
done < state/tested

# alone <repository> <modules>: the repository's tests in a run of their own; this run decides its state.
alone() {
  local n=$1 modules=$2 log="logs/test-$1.log" t0 status count first
  t0=$(date +%s)
  (cd composed && perl -e 'alarm shift; exec @ARGV' "${SWEEP_TEST_TIMEOUT:-1800}" \
    swift test --skip-build -c "$configuration" --filter "^($modules)\\.") > "$log" 2>&1
  status=$?
  count=$( (grep -E -o 'Test run with [0-9]+ tests?' "$log" | grep -E -o '[0-9]+' | tail -1; \
    grep -E -o 'Executed [0-9]+ tests?' "$log" | grep -E -o '[0-9]+' | tail -1) | awk '{s += $1} END {print s + 0}')
  echo "$n alone: exit $status, $count tests, $(( $(date +%s) - t0 )) s"
  if [ $status -eq 0 ]; then
    say "$n" green "its tests pass" "$count"
    return
  fi
  if [ $status -eq 142 ]; then
    first="its tests did not end within ${SWEEP_TEST_TIMEOUT:-1800} s"
  else
    first=$(grep -m1 -E '✘|: error: |Fatal error|Assertion failed|Precondition failed|exited with signal|signal [0-9]+|crashed' "$log" \
      | sed -E 's#^/[^:]*/(packages|fleet)/##' | cut -c1-600)
    [ -n "$first" ] || first="swift test ended with exit status $status: $(tail -1 "$log" | cut -c1-400)"
  fi
  say "$n" red "a test fails: $first" "$count"
}

tests_started=$(date +%s)
if [ -s state/modmap ]; then
  : > state/failing
  : > state/reported
  split -l "${SWEEP_CHUNK:-25}" state/modmap state/chunk-
  for chunk in state/chunk-*; do
    k=${chunk##*-}
    remaining=$(( deadline - $(date +%s) ))
    [ "$remaining" -gt 60 ] || break
    limit=${SWEEP_CHUNK_TIMEOUT:-2400}
    [ "$limit" -gt "$remaining" ] && limit=$remaining
    filter=$(awk '{print $2}' "$chunk" | paste -s -d '|' -)
    t0=$(date +%s)
    (cd composed && perl -e 'alarm shift; exec @ARGV' "$limit" \
      swift test --skip-build -c "$configuration" --filter "^($filter)\\." --xunit-output "$work/logs/xunit-$k.xml") \
      > "logs/test-chunk-$k.log" 2>&1
    status=$?
    echo "chunk $k: $(wc -l < "$chunk" | tr -d ' ') repositories, exit $status after $(( $(date +%s) - t0 )) s"
    if [ -s "logs/xunit-$k.xml" ]; then
      awk '{print $1}' "$chunk" >> state/reported
      continue
    fi
    [ $status -eq 0 ] && continue
    # No report (on macOS SwiftPM fails to write it when a test's name holds a `<`, and exits 1): the run's
    # output decides. With no failure in it every test passed; otherwise each repository a failure names, by its
    # path or its test file, runs alone, and every repository of the chunk when no failure names one.
    perl -pe 's/\e\[[0-9;]*m//g' "logs/test-chunk-$k.log" \
      | grep -E '✘|: error: |Fatal error|Assertion failed|Precondition failed|exited with signal|crashed' > state/failures || true
    [ $status -eq 142 ] && echo "the chunk's run did not end within $limit s" >> state/failures
    : > state/named
    sed -E -n 's#.*/(fleet|packages)/([^/]+)/.*#\2#p' state/failures >> state/named
    for file in $(sed -E -n 's#.* at ([^/:]+\.swift):[0-9]+.*#\1#p' state/failures | sort -u); do
      (cd fleet && find ./*/Tests -name "$file" 2>/dev/null | cut -d/ -f2) >> state/named
    done
    if [ -s state/failures ]; then
      if grep -qxF -f <(awk '{print $1}' "$chunk") state/named && [ $status -ne 142 ]; then
        cat state/named >> state/failing
      else
        awk '{print $1}' "$chunk" >> state/failing
      fi
    fi
  done
  # Each test case of the reports, XCTest and Swift Testing, counted by module, with its failures.
  cat logs/xunit-*.xml 2>/dev/null | awk '
    /<testcase/ { match($0, /classname="[^"]*"/); c = substr($0, RSTART + 11, RLENGTH - 12); split(c, p, "."); m = p[1];
                  total[m]++; current = m }
    /<failure|<error/ { if (current != "") failed[current]++ }
    END { for (m in total) print m, total[m], failed[m] + 0 }' > state/xunit
  while read -r n modules; do
    total=0; failed=0; missing=no
    for m in $(echo "$modules" | tr '|' ' '); do
      line=$(awk -v m="$m" '$1 == m' state/xunit)
      if [ -z "$line" ]; then
        missing=yes
        total=$((total + $(grep -c "^$m\." logs/list.txt)))
        continue
      fi
      total=$((total + $(echo "$line" | awk '{print $2}')))
      failed=$((failed + $(echo "$line" | awk '{print $3}')))
    done
    chunk=$(grep -l "^$n " state/chunk-* | head -1)
    if [ $missing = no ] && [ $failed -eq 0 ]; then
      say "$n" green "its tests pass" "$total"
    elif [ $missing = yes ] && [ -f "logs/test-chunk-${chunk##*-}.log" ] && ! grep -qxF "$n" state/reported \
      && ! grep -qxF "$n" state/failing; then
      say "$n" green "its tests pass (its chunk's run, without a report)" "$total"
    elif [ "$(date +%s)" -ge "$deadline" ]; then
      say "$n" notrun "the part's time ran out before its tests ran alone"
    else
      alone "$n" "$modules"
    fi
  done < state/modmap
fi
echo "tests: $(( $(date +%s) - tests_started )) s"
notrun "the part ended before this repository's tests ran"

jq -n -c --arg part "$part" --argjson build "$build_seconds" --argjson rounds "$round" \
  --argjson tests "$(( $(date +%s) - tests_started ))" \
  '{part: $part, build_seconds: $build, rounds: $rounds, test_seconds: $tests}' > timing.json
