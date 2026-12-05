#!/usr/bin/env bash
# post.sh <record>...
#
# Posts each sweep record to rule.codes, except a probe's, which keeps a copy that can be asked: the state of each
# repository's commit on the record's platform, and its lint counts. The record on the branch `sweeps` stays the
# evidence of record, so in a sweep a post that fails is a warning and never fails the sweep.
#
# Records are given oldest first: rule.codes keeps, for a commit, when its present state began, and an earlier
# record never replaces a later one.
#
# Environment: CENSUS_READING_SECRET, the secret a post to census is signed with; CENSUS_SWEEPS, the address
# (default https://rule.codes/hooks/census/sweeps); POST_STRICT ("true" ends with an error when a record was not
# taken, for a load whose count must be known).
set -uo pipefail

address=${CENSUS_SWEEPS:-https://rule.codes/hooks/census/sweeps}
strict=${POST_STRICT:-false}
if [ -z "${CENSUS_READING_SECRET:-}" ]; then
  echo "::warning::the secret CENSUS_READING_SECRET is not set: no record is posted"
  [ "$strict" = true ] && exit 1
  exit 0
fi
taken=0
missed=0
for record in "$@"; do
  # A sweep of some repositories only (a probe) is a trial: rule.codes does not hold it.
  case "$record" in */records/*-probe/*|*/records/*-partial/*) echo "skipped $record"; continue ;; esac
  signature=$(openssl dgst -sha256 -hmac "$CENSUS_READING_SECRET" < "$record" | awk '{print $NF}')
  status=$(curl -sS --retry 5 --retry-all-errors -m 120 -o answer.txt -w '%{http_code}' -X POST \
    -H "Content-Type: application/vnd.census.sweep+json" \
    -H "X-Hub-Signature-256: sha256=$signature" \
    --data-binary @"$record" "$address") || status=000
  if [ "$status" = 201 ]; then
    taken=$((taken + 1))
    echo "$status $record $(cat answer.txt 2>/dev/null)"
  else
    missed=$((missed + 1))
    echo "::warning::rule.codes did not take $record: $status $(head -c 300 answer.txt 2>/dev/null)"
  fi
done
rm -f answer.txt
echo "taken: $taken, not taken: $missed"
[ "$strict" = true ] && [ "$missed" -gt 0 ] && exit 1
exit 0
