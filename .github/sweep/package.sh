#!/usr/bin/env bash
# package.sh <platform> <part id> <work directory>
#
# Builds the packages of one group of a daily sweep each on its own, from nothing, and writes one line of JSON for
# each to <work directory>/results.jsonl in the shape part.sh writes. <platform> is windows (every trait on, build
# and tests) or embedded (a build in Embedded Swift of the target `embedded-target:` names, or else of every
# library target embedded.jq selects: not an integration, test support, a macro or one that links swift-syntax,
# and whose sources do not import Testing or XCTest). The Embedded flag comes from a toolset on SwiftPM's native
# build system, which gives it to the package's targets and not to macros, which are built for the host:
# -Xswiftc, and a toolset on swiftbuild, reach the macros too, and swift-syntax does not compile in Embedded Swift.
#
# Every repository of rule-codes a package depends on comes from a checkout at the head the sweep read at its
# start: each root's mirrors point SwiftPM at those checkouts, and a resolved checkout at any other commit makes
# the package notrun.
#
# States: green, red (it or its tests do not compile, a test fails, or a step hangs: no output for 15 minutes), notbuilt (the first error is in a
# package it depends on, of rule-codes or not), notrun (the sweep could not measure it: a fetch, a resolve that needs the network, a
# tool that crashed twice, a time limit while its output still moved, or the part's own deadline).
#
# Environment: SWEEP_DEADLINE (seconds this script may run, default 3600), SWEEP_BUILD_FLAGS (more flags for
# swift build and swift test), SWEEP_SCRATCH (the build folder; Windows needs a short one).
set -uo pipefail

platform=$1
part=$2
work=$(cd "$3" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
cd "$work"
mkdir -p fleet logs state
: > results.jsonl
started=$(date +%s)
deadline=$((started + ${SWEEP_DEADLINE:-3600}))
scratch=${SWEEP_SCRATCH:-$work/scratch}

# jq on Windows ends its lines with CR; every value read from it loses that.
jq() { command jq "$@" | tr -d '\r'; }

jq -r --arg p "$part" '.parts[] | select(.id == $p) | .members[]' plan.json > state/members
jq -r --arg p "$part" '.parts[] | select(.id == $p) | .tested[]' plan.json > state/tested
jq -r '.[].name' heads.json > state/fleet

sha() { jq -r --arg n "$1" '.[] | select(.name == $n) | .sha' heads.json; }
# The owner heads.json names: census keys each result by owner and name.
owner() { jq -r --arg n "$1" '.[] | select(.name == $n) | .owner // "rule-codes"' heads.json; }

# say <name> <state> <detail> [seconds]
say() {
  jq -n -c --arg name "$1" --arg owner "$(owner "$1")" --arg sha "$(sha "$1")" --arg state "$2" --arg detail "$3" \
    --arg part "$part" --arg platform "$platform" --arg seconds "${4:-}" \
    '{name: $name, owner: $owner, sha: $sha, state: $state, detail: $detail, part: $part, platform: $platform, tests: null,
      seconds: (if $seconds == "" then null else ($seconds | tonumber) end)}' >> results.jsonl
  echo "$2 $1 ${3:0:200}"
  # The per-package logs are an artifact; the record job gives each red result the reason its log states (`rule
  # codes sweep reason`), as rule does not build on Windows yet. The last lines of a failure stand in the job's log.
  if [ "$2" != green ] && [ -s "${log:-}" ]; then
    echo "::group::$1: the last 40 lines of its log"; tail -40 "$log" | tr -d '\r' | cut -c1-400; echo "::endgroup::"
  fi
}

# A path SwiftPM and git both read: C:/a/b on Windows.
native() { if command -v cygpath > /dev/null; then cygpath -m "$1"; else echo "$1"; fi; }

# ---- fetch every repository of the group at its head, with a branch main there for the mirrors

jq -r --rawfile members state/members '
  ($members | split("\n")) as $in | .[] | select(.name as $x | $in | index($x)) | "\(.name) \(.sha)"' heads.json \
  | xargs -P 16 -n 2 "$here/fetch.sh" fleet 2> logs/fetch.log
while read -r n; do
  [ -d "fleet/$n/.git" ] && git -C "fleet/$n" branch -q -f main HEAD 2>> logs/fetch.log
done < state/members

mirrors=$(while read -r n; do
  [ -d "fleet/$n/.git" ] && jq -n -c --arg o "https://github.com/rule-codes/$n" --arg m "$(native "$work/fleet/$n")" \
    '{original: $o, mirror: $m}'
done < state/members | jq -s -c '{object: ., version: 1}')

# The step's limits in seconds: the whole step, and how long it may run without writing a line (a hang).
limit_resolve=2400 limit_build=3600 limit_test=2400 stall=900

# kill_tree <pid>: the process and every process it started. On Windows a native child (swift-frontend, a test)
# outlives its parent's signal and holds the build folder, so taskkill ends the tree.
kill_tree() {
  if [ -r "/proc/$1/winpid" ] && command -v taskkill > /dev/null; then
    taskkill //F //T //PID "$(cat "/proc/$1/winpid")" > /dev/null 2>&1
  fi
  kill -TERM "$1" 2> /dev/null; sleep 5; kill -KILL "$1" 2> /dev/null
}

# run <seconds> <command>...: the command's status; 124 when its time ran out, 125 when it wrote nothing for $stall
# seconds. Output goes to $log.
run() {
  local seconds=$1 pid start now size last moved status=0; shift
  # No step runs past the part's deadline, so the job ends within its timeout and writes what it reached.
  [ $((deadline - $(date +%s))) -lt "$seconds" ] && seconds=$((deadline - $(date +%s)))
  [ "$seconds" -lt 60 ] && seconds=60
  echo "+ $*" >> "$log"
  "$@" >> "$log" 2>&1 &
  pid=$!
  start=$(date +%s); moved=$start; last=-1
  while kill -0 "$pid" 2> /dev/null; do
    sleep 5
    now=$(date +%s); size=$(wc -c < "$log")
    if [ "$size" != "$last" ]; then last=$size; moved=$now; fi
    if [ $((now - start)) -ge "$seconds" ]; then
      echo "package.sh: stopped after $seconds s" >> "$log"; kill_tree "$pid"; wait "$pid" 2> /dev/null; return 124
    fi
    if [ $((now - moved)) -ge "$stall" ]; then
      echo "package.sh: no output for $stall s; stopped" >> "$log"; kill_tree "$pid"; wait "$pid" 2> /dev/null; return 125
    fi
  done
  wait "$pid" || status=$?
  return "$status"
}

# The errors a package's own code or tests give, as the log states them.
errors='^.+:[0-9]+:[0-9]+: error: |: error: |recorded an issue|✘|Fatal error|Assertion failed|Precondition failed|exited with signal|^error: '

# swiftpm <seconds> <command>...: once more when the Swift tool itself crashed. SwiftPM ends with 0 or 1 by itself;
# any other status, without an error in what it wrote, is a crash (139 and 132 are signals; on Windows a native
# crash whose code has no signal, such as 127, is cut to its low byte).
swiftpm() {
  local status=0 from
  from=$(wc -l < "$log")
  run "$@" || status=$?
  if crashed "$status" "$from"; then
    echo "package.sh: the Swift tool crashed with status $status; once more" >> "$log"
    status=0
    from=$(wc -l < "$log")
    run "$@" || status=$?
    if crashed "$status" "$from"; then return 126; fi
  fi
  return "$status"
}

# crashed <status> <line>: the status is a crash and the log holds no error of the package after that line.
crashed() {
  case "$1" in 0|1|124|125) return 1 ;; esac
  ! tail -n "+$(($2 + 1))" "$log" | tr -d '\r' | grep -qE "$errors"
}

# The log without colours and CR.
plain() { sed -E "s/$(printf '\033')\[[0-9;]*m//g; s/$(printf '\033')\]8;;[^$(printf '\033')]*$(printf '\033')\\\\//g" "$log" | tr -d '\r'; }
# The first error in the log, the compiler's own first, and the repository whose files it names, if any.
first_error() {
  plain | { grep -m1 -E '^.+:[0-9]+:[0-9]+: error: ' || plain | grep -m1 -E "$errors"; } \
    | sed -E 's#^.*[/\\](fleet|checkouts)[/\\]#\1/#' | cut -c1-400
}
# The last line the step wrote before package.sh's own.
last_line() { plain | grep -v '^package.sh: ' | grep -v '^[[:space:]]*$' | tail -1 | cut -c1-300; }
error_owner() {
  plain | grep -m1 -E '^.+:[0-9]+:[0-9]+: error: ' | sed -n -E 's#.*[/\\]checkouts[/\\]([^/\\]+)[/\\].*#\1#p'
}

# judge <name> <step> <status>: the state of a step that failed.
judge() {
  local name=$1 step=$2 status=$3 error owner
  case "$status" in
    124|137)
      say "$name" notrun "$step reached its time limit with its output still moving; its last line: $(last_line)" "$(( $(date +%s) - t0 ))"; return ;;
    125)
      say "$name" red "$step hung: no output for $stall s; its last line: $(last_line)" "$(( $(date +%s) - t0 ))"; return ;;
    126)
      say "$name" notrun "SwiftPM crashed twice in $step, before any error of the package: $(last_line)" "$(( $(date +%s) - t0 ))"; return ;;
  esac
  error=$(first_error)
  owner=$(error_owner)
  # The first error is in a dependency's files, of rule-codes or not: the dependency has the fault, and its
  # issue (or, outside rule-codes, an issue filed by hand) names it once for every package that uses it.
  if [ -n "$owner" ] && [ "$owner" != "$name" ]; then
    say "$name" notbuilt "it depends on $owner: $error" "$(( $(date +%s) - t0 ))"; return
  fi
  if [ -z "$error" ]; then error="$step exited with status $status: $(tail -1 "$log" | cut -c1-300)"; fi
  say "$name" red "$error" "$(( $(date +%s) - t0 ))"
}

# check <name>: every resolved repository of rule-codes is at the sweep's head.
check() {
  local d n want got
  for d in "$scratch"/checkouts/*/; do
    [ -d "$d" ] || continue
    n=$(basename "$d")
    grep -qxF "$n" state/fleet || continue
    want=$(sha "$n")
    got=$(git -C "$d" rev-parse HEAD 2>/dev/null)
    if [ "$want" != "$got" ]; then echo "$n is at ${got:0:7}, not ${want:0:7}"; return 1; fi
  done
}

# measure <name> <directory>: resolve, build and test one package root.
measure() {
  local name=$1 dir=$2 status target flags path
  mkdir -p "$dir/.swiftpm/configuration"
  printf '%s\n' "$mirrors" > "$dir/.swiftpm/configuration/mirrors.json"
  rm -rf "$scratch"
  status=0
  (cd "$dir" && swiftpm "$limit_resolve" swift package resolve --scratch-path "$scratch") || status=$?
  # A resolve that hung (no output for $stall s, status 125) is tried once more; the report then keeps its last line.
  if [ "$status" -eq 125 ]; then
    echo "package.sh: the resolve hung; once more" >> "$log"
    rm -rf "$scratch"; status=0
    (cd "$dir" && swiftpm "$limit_resolve" swift package resolve --scratch-path "$scratch") || status=$?
  fi
  if [ "$status" -ne 0 ]; then
    if grep -qE 'Failed to clone|Could not resolve host|no connectivity|Failed to connect|unable to access' "$log"; then
      say "$name" notrun "the resolve needed the network and failed: $(first_error)" "$(( $(date +%s) - t0 ))"
    else
      judge "$name" resolve "$status"
    fi
    return 1
  fi
  if ! mismatch=$(check); then
    say "$name" notrun "a dependency did not resolve at the sweep's head: $mismatch" "$(( $(date +%s) - t0 ))"
    return 1
  fi
  case "$platform" in
    windows)
      (cd "$dir" && swiftpm "$limit_build" swift build --enable-all-traits ${SWEEP_BUILD_FLAGS:-} --scratch-path "$scratch") \
        || { judge "$name" build $?; return 1; }
      if grep -q 'testTarget' "$dir/Package.swift"; then
        (cd "$dir" && swiftpm "$limit_test" swift test --enable-all-traits ${SWEEP_BUILD_FLAGS:-} --scratch-path "$scratch") \
          || { judge "$name" test $?; return 1; }
      fi
      ;;
    embedded)
      # The target `embedded-target:` names, or else every library target that can be freestanding (embedded.jq).
      target=$(jq -r --arg n "$name" '.[$n].target // ""' meta.json)
      jq -n '{schemaVersion: "1.0", swiftCompiler: {extraCLIOptions: ["-enable-experimental-feature", "Embedded"]}}' \
        > "$work/state/embedded-toolset.json"
      flags=(--build-system native --toolset "$work/state/embedded-toolset.json")
      if [ -n "$target" ]; then
        targets=("$target")
      else
        (cd "$dir" && timeout -k 60 600 swift package dump-package --scratch-path "$scratch" > "$work/state/dump.json" 2>> "$log") \
          || { judge "$name" dump-package $?; return 1; }
        targets=()
        # jq cannot read sources: a target that imports Testing or XCTest, which come with the toolchain, is out too.
        while IFS= read -r t; do
          path=$(jq -r --arg t "$t" '.targets[] | select(.name == $t) | .path // "Sources/\($t)"' "$work/state/dump.json")
          grep -rqE --include='*.swift' \
            '^[[:space:]]*((@testable|@_exported|public|package|internal)[[:space:]]+)*import[[:space:]]+(Testing|XCTest)([^[:alnum:]_]|$)' \
            "$dir/$path" 2> /dev/null && continue
          targets+=("$t")
        done < <(jq -r -f "$here/embedded.jq" "$work/state/dump.json")
        if [ "${#targets[@]}" -eq 0 ]; then
          say "$name" notrun "it has no library target Embedded Swift can build (each is a macro, links swift-syntax or uses a test framework, an integration or test support)" "$(( $(date +%s) - t0 ))"
          return 1
        fi
      fi
      for t in "${targets[@]}"; do
        (cd "$dir" && swiftpm "$limit_build" swift build "${flags[@]}" --target "$t" ${SWEEP_BUILD_FLAGS:-} --scratch-path "$scratch") \
          || { judge "$name" build $?; return 1; }
      done
      ;;
  esac
}

while read -r name; do
  log="$work/logs/$name.log"
  : > "$log"
  t0=$(date +%s)
  if [ "$t0" -ge "$deadline" ]; then
    say "$name" notrun "the part's time ran out before this package"
    continue
  fi
  if [ ! -d "fleet/$name/.git" ]; then
    say "$name" notrun "its checkout could not be fetched: $(head -1 logs/fetch.log)"
    continue
  fi
  measure "$name" "fleet/$name" || continue
  # A package's second package of tests, as the old Windows job ran it.
  if [ "$platform" = windows ] && [ -f "fleet/$name/Tests/Package.swift" ]; then
    measure "$name" "fleet/$name/Tests" || continue
  fi
  say "$name" green "" "$(( $(date +%s) - t0 ))"
done < state/tested
rm -rf "$scratch"

jq -n -c --arg part "$part" --argjson seconds "$(( $(date +%s) - started ))" '{part: $part, seconds: $seconds}' > timing.json
echo "results: $(jq -s -c 'group_by(.state) | map({key: .[0].state, value: length}) | from_entries' results.jsonl)"
