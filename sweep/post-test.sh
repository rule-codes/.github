#!/usr/bin/env bash
# The test of sweep/post.sh against a stand-in for rule.codes on 127.0.0.1: one that answers 401 once and then 201,
# and one that always answers 503. It needs the census command (CENSUS, out/census when not set) and nc (OpenBSD).
#
#   sweep/post-test.sh
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
export CENSUS=${CENSUS:-out/census}
export CENSUS_READING_SECRET=stand-in
export POST_WAITS="1 1 1 1 1"
export POST_TIMEOUT=30
work=$(mktemp -d)
port=$((20000 + RANDOM % 10000))
export CENSUS_SITE=http://127.0.0.1:$port
mkdir -p "$work/records/linux"
echo '{"stand-in": true}' > "$work/records/linux/1797000000-1.json"
failed=0

# Answers each connection with the next status of its arguments, the last one for good, and logs each one it gave.
serve() {
    local answers=("$@") next=0
    while :; do
        printf 'HTTP/1.1 %s\r\nContent-Type: text/plain\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok' "${answers[next]}" \
            | nc -l -N 127.0.0.1 "$port" > /dev/null || break
        echo "${answers[next]}" >> "$work/answers"
        [ "$next" -lt $((${#answers[@]} - 1)) ] && next=$((next + 1))
    done
}

# Runs post.sh against a stand-in with the answers given; its output is in $work/output, its status in $status.
run() {
    : > "$work/answers"
    serve "$@" &
    local server=$!
    sleep 1
    "$here/post.sh" "$work/records/linux/1797000000-1.json" > "$work/output" 2>&1
    status=$?
    # The nc that listens for the stand-in, first: the stand-in ends when its nc is stopped.
    pkill -P "$server" nc 2> /dev/null
    kill "$server" 2> /dev/null
    wait "$server" 2> /dev/null
    sleep 1
}

expect() {
    if eval "$2"; then echo "ok: $1"; else echo "FAILED: $1"; cat "$work/output"; failed=1; fi
}

run "401 Unauthorized" "201 Created"
expect "401 once, then 201: post.sh succeeds" '[ "$status" -eq 0 ]'
expect "401 once, then 201: two answers given" '[ "$(wc -l < "$work/answers")" -eq 2 ]'
expect "401 once, then 201: the record is taken at try 2" 'grep -q "try 1 of 6: .* was not taken (401)" "$work/output" && grep -q "\"posted\":true" "$work/output"'

run "503 Service Unavailable"
expect "always 503: post.sh fails" '[ "$status" -eq 1 ]'
expect "always 503: it fails after the sixth try" 'grep -q "try 6 of 6: .* was not taken (503)" "$work/output" && ! grep -q "try 7" "$work/output"'
expect "always 503: it says how to post the record again" 'grep -q "::error::.*gh workflow run sweep-post.yml .*--field records='"'"'linux/1797000000-1.json'"'"'" "$work/output"'
echo "the stand-in answered $(wc -l < "$work/answers") times"

run "403 Forbidden"
expect "403: post.sh fails at once" '[ "$status" -eq 1 ] && [ "$(wc -l < "$work/answers")" -eq 1 ]'

# A record that was never written (an unmatched glob) is not waited for: no census is asked.
CENSUS=false "$here/post.sh" "$work/records/linux/*-2.json" > "$work/output" 2>&1
status=$?
expect "no file: post.sh fails at once" '[ "$status" -eq 1 ] && grep -q "is no file" "$work/output" && ! grep -q "try 1" "$work/output"'

rm -rf "$work"
exit "$failed"
