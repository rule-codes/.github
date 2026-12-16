#!/bin/bash
# `rule codes fork surface` on public forks. Each fork is cloned fresh and gets `rule codes lint --fix` first;
# nothing is pushed:
#
#   macos/fork-surface.sh <rule> <work folder>      with ONLY="owner/repo[@ref] [owner/repo[@ref] ...]"
#
# Leaves surface.txt (what the command printed), surface.jsonl and lint-<repo>.txt in <work folder>/out.
# Exit: the command's own.
set -uo pipefail
B=$1 W=$2; [ -n "${ONLY// }" ] || { echo "fork-surface needs only=owner/repo [owner/repo ...]"; exit 2; }
mkdir -p "$W/out" "$W/src"
dirs=()
for repo in $ONLY; do
  name="${repo%%@*}"; name="${name#*/}"; S="$W/src/$name"
  "$(dirname "$0")/clone.sh" "$repo" "$S" || exit 2
  (cd "$S" && "$B" codes lint --fix) > "$W/out/lint-$name.txt" 2>&1
  echo "lint --fix on $repo: exit $?, $(git -C "$S" status --short | wc -l | tr -d ' ') files changed"
  dirs+=("$S")
done
"$B" codes fork surface --work "$W/surface" --output "$W/out/surface.jsonl" "${dirs[@]}" > "$W/out/surface.txt" 2>&1
st=$?; cat "$W/out/surface.txt"; echo "rule codes fork surface exit $st"; exit $st
