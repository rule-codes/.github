#!/usr/bin/env bash
# fetch.sh <directory> <repository> <commit>
# A checkout of rule-codes/<repository> at <commit>, one commit deep, in <directory>/<repository>.
set -euo pipefail
dir="$1/$2"
if [ -d "$dir/.git" ]; then exit 0; fi
for attempt in 1 2 3 4; do
  rm -rf "$dir"
  if git init -q "$dir" \
    && git -C "$dir" fetch -q --depth 1 "https://github.com/rule-codes/$2" "$3" \
    && git -C "$dir" checkout -q FETCH_HEAD; then
    exit 0
  fi
  sleep $((attempt * 5))
done
# A failed last attempt leaves an empty .git, which a caller would take for a checkout.
rm -rf "$dir"
echo "cannot fetch rule-codes/$2 at $3" >&2
exit 1
