#!/usr/bin/env bash
# claim.sh <kind> <platform>
#
# Claims the start of <platform>'s whole sweep on the runners of <kind> (linux, macos or windows): it writes the time
# to starts/<kind>/<platform> on the branch sweeps and pushes it. It exits 1, and claims nothing, when another
# platform of the same kind claimed a whole sweep less than an hour ago: that sweep waits for a later census run.
# A push that another claim beat reads the branch again, so of two claims at once one goes and one waits. Any other
# failure exits 0: a claim that cannot be read or written never stops a sweep.
#
# It runs in a checkout of this repository whose token may push to the branch sweeps.
set -uo pipefail

kind=$1
platform=$2
dir=$(mktemp -d)
trap 'git worktree remove --force "$dir" > /dev/null 2>&1; rm -rf "$dir"' EXIT

for attempt in 1 2 3 4 5; do
  git worktree remove --force "$dir" > /dev/null 2>&1; rm -rf "$dir"
  git fetch -q origin sweeps 2> /dev/null && git worktree add -q --detach "$dir" FETCH_HEAD 2> /dev/null || {
    echo "The branch sweeps could not be read; the whole sweep goes on without a claim."
    exit 0
  }
  now=$(date -u +%s)
  for f in "$dir/starts/$kind"/*; do
    [ -f "$f" ] && [ "$(basename "$f")" != "$platform" ] || continue
    at=$(cat "$f")
    since=$(date -u -d "$at" +%s 2> /dev/null) || continue
    if [ $((now - since)) -lt 3600 ]; then
      echo "The whole $(basename "$f") sweep started at $at, less than an hour ago, on the same $kind runners: this whole sweep waits for a later census run."
      exit 1
    fi
  done
  mkdir -p "$dir/starts/$kind"
  date -u +%FT%TZ > "$dir/starts/$kind/$platform"
  git -C "$dir" add -A
  git -C "$dir" -c user.name="Coen ten Thije Boonkkamp" -c user.email="coen@coenttb.com" \
    commit -q -m "The whole $platform sweep starts on the $kind runners"
  if git -C "$dir" push -q origin HEAD:refs/heads/sweeps 2> /dev/null; then
    echo "Claimed the whole $platform sweep's start on the $kind runners."
    exit 0
  fi
  sleep $((attempt * 2))
done
echo "The claim could not be pushed; the whole sweep goes on without one."
exit 0
