#!/bin/bash
# A git credential helper for github.com: answers a repository of rule-codes or rule-works with the read-only token
# of its owner, from MACOS_READ_RULE_CODES or MACOS_READ_RULE_WORKS. It needs credential.useHttpPath to see the
# owner. An empty variable answers nothing, so git fails as it did without a helper. The token is never printed
# to the log: git reads it from this helper's output.
[ "${1:-}" = get ] || exit 0
host="" path=""
while IFS= read -r line && [ -n "$line" ]; do
  case "$line" in host=*) host=${line#host=} ;; path=*) path=${line#path=} ;; esac
done
[ "$host" = github.com ] || exit 0
case "${path%%/*}" in
  rule-codes) token=${MACOS_READ_RULE_CODES:-} ;;
  rule-works) token=${MACOS_READ_RULE_WORKS:-} ;;
  *) token="" ;;
esac
[ -n "$token" ] || exit 0
printf 'username=x-access-token\npassword=%s\n' "$token"
