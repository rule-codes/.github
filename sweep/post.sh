#!/usr/bin/env bash
# Posts records to rule.codes with `census post --strict`, one record at a time, oldest first as given, and
# tries a record again while rule.codes does not take it: after a timeout, a refused connection, 401, 429 or a 5xx.
# Another refusal (400, 403, 404, 413, ...) is rule.codes' answer and is not tried again. It fails after the last
# try of a record and says how to post the records it missed again. A record that is not a file fails at once.
#
#   sweep/post.sh [--kind <kind>] <record>...
#
# The kind is sweep when not given; the Reports job posts interface, coverage and conformances with it.
# CENSUS is the command (out/census when not set). POST_WAITS are the seconds waited before each next try; the
# default makes six tries over ten and a half minutes. POST_TIMEOUT is the most seconds one try may take.
set -uo pipefail

kind=sweep
if [ "${1:-}" = --kind ]; then
    kind=$2
    shift 2
fi

census=${CENSUS:-out/census}
read -r -a waits <<< "${POST_WAITS:-30 60 120 180 240}"
limit=${POST_TIMEOUT:-300}
tries=$((${#waits[@]} + 1))
missed=()

lost=()
for record in "$@"; do
    # A record that is not a file was never written (an unmatched glob, a Record step that failed): no try can post it.
    if [ ! -f "$record" ]; then
        echo "::error::$record is no file: the record was not written, so nothing is posted"
        lost+=("$record")
        continue
    fi
    for ((try = 1; try <= tries; try++)); do
        output=$(timeout "$limit" "$census" post --kind "$kind" --strict "$record" 2>&1)
        status=$?
        echo "$output"
        [ "$status" -eq 0 ] && break
        # census writes `census: ::warning::the census did not take <record>: <status> <body>` for an answer it did
        # not want.
        code=$(sed -n 's/^\(census: \)\{0,1\}::warning::the census did not take .*: \([0-9][0-9][0-9]\)\( .*\)\{0,1\}$/\2/p' <<< "$output" | tail -n 1)
        if grep -q 'CENSUS_READING_SECRET is not set' <<< "$output" \
            || { [[ $code == 4* ]] && [ "$code" != 401 ] && [ "$code" != 429 ]; }; then
            echo "try $try of $tries: rule.codes refused $record with ${code:-no status}; it is not tried again"
            try=$((tries + 1))
            break
        fi
        if [ "$try" -lt "$tries" ]; then
            echo "try $try of $tries: $record was not taken (${code:-$([ "$status" -eq 124 ] && echo timeout || echo no answer)}); the next try in ${waits[try - 1]} seconds"
            sleep "${waits[try - 1]}"
        else
            echo "try $try of $tries: $record was not taken (${code:-$([ "$status" -eq 124 ] && echo timeout || echo no answer)})"
        fi
    done
    [ "$try" -gt "$tries" ] && missed+=("$record")
done

[ ${#missed[@]} -eq 0 ] && [ ${#lost[@]} -eq 0 ] && exit 0
for record in ${missed[@]+"${missed[@]}"}; do
    if [ "$kind" != sweep ]; then
        echo "::error::rule.codes did not take $record; the next sweep reads it again"
        continue
    fi
    # The workflow sweep-post takes a glob under records/ on the branch sweeps.
    glob=${record##*/records/}
    echo "::error::rule.codes did not take $record. Post it again with the workflow sweep-post: gh workflow run sweep-post.yml --repo rule-codes/.github --field records='$glob'"
done
exit 1
