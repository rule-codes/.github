#!/bin/bash
# Clones a repository at a branch, a tag or a commit into a folder, and prints "owner/repo <short commit>":
#
#   clone.sh <owner/repo[@ref]> <folder>
#
# A branch or tag is cloned by name. A commit (7 to 40 hex digits that name no branch or tag) is cloned without
# --branch, fetched when the clone lacks it, and checked out. No ref: the default branch. A failure prints the value
# it was given and git's own error, and exits 2. A private repository is read with the token that git's credential
# helper gives (macos/credential.sh, set by the workflow macos); a public one needs none.
set -uo pipefail
value=$1 S=$2
repo=${value%%@*} ref=""; case "$value" in *@*) ref=${value#*@} ;; esac
fail() { echo "clone failed: $value: $1"; [ -z "${2:-}" ] || sed 's/^/  /' <<< "$2"; exit 2; }
case "$value" in *@) fail "no ref after @" ;; esac
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || fail "not owner/repo"
url="https://github.com/$repo"
rm -rf "$S"; mkdir -p "$(dirname "$S")"
if [ -z "$ref" ]; then
  err=$(git clone --quiet --filter=blob:none "$url" "$S" 2>&1) || fail "git clone" "$err"
elif [[ "$ref" =~ ^[0-9a-fA-F]{7,40}$ ]] && ! git ls-remote --exit-code --heads --tags "$url" "$ref" > /dev/null 2>&1; then
  err=$(git clone --quiet --filter=blob:none --no-checkout "$url" "$S" 2>&1) || fail "git clone" "$err"
  # A commit on no branch or tag is fetched by its full id; a short id must be reachable from one.
  if ! git -C "$S" cat-file -e "$ref^{commit}" 2> /dev/null; then
    err=$(git -C "$S" fetch --quiet origin "$ref" 2>&1) || fail "commit $ref is not in $repo" "$err"
  fi
  err=$(git -C "$S" checkout --quiet --detach "$ref" 2>&1) || fail "git checkout $ref" "$err"
elif git check-ref-format "refs/heads/$ref"; then
  err=$(git clone --quiet --filter=blob:none --branch "$ref" "$url" "$S" 2>&1) || fail "git clone --branch $ref" "$err"
else
  fail "'$ref' is neither a branch, a tag nor a commit of 7 to 40 hex digits"
fi
echo "$repo $(git -C "$S" rev-parse --short HEAD)"
