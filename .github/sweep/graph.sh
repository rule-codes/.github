#!/usr/bin/env bash
# graph.sh <fleet directory> <heads.json>
# Prints the graph of the fleet as JSON: for each checkout that has a Package.swift, its name, commit, layer
# and platforms (from .github/metadata.yaml; empty is every platform), number of Swift files, and the repositories of rule-codes its manifests name.
set -euo pipefail
fleet=$1
heads=$2
for dir in "$fleet"/*/; do
  name=$(basename "$dir")
  [ -f "$dir/Package.swift" ] || continue
  layer=$(sed -n 's/^layer:[[:space:]]*//p' "$dir/.github/metadata.yaml" 2>/dev/null | head -1 | tr -d '"')
  platforms=$(sed -n 's/^platforms:[[:space:]]*//p' "$dir/.github/metadata.yaml" 2>/dev/null | head -1 | tr -d '"'"'"' ')
  files=$(find "$dir/Sources" "$dir/Tests" -name '*.swift' 2>/dev/null | wc -l | tr -d ' ' || true)
  deps=$(cat "$dir"/Package*.swift | grep -o 'github\.com/rule-codes/[A-Za-z0-9._-]*' \
    | sed 's#.*/##; s/\.git$//' | sort -u | grep -vx "$name" || true)
  jq -n -c --arg name "$name" --arg layer "$layer" --arg platforms "$platforms" --argjson files "$files" --arg deps "$deps" \
    --slurpfile heads "$heads" \
    '{name: $name, sha: ($heads[0][] | select(.name == $name) | .sha), layer: $layer, platforms: $platforms, files: $files,
      deps: ($deps | split("\n") | map(select(length > 0)))}'
done | jq -s '. as $all | ($all | map(.name)) as $names
  | map(.deps |= map(select(. as $d | $names | index($d))))'
