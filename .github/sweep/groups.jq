# groups.jq: the groups of a daily sweep (Windows or Embedded), in which each package is built on its own.
#
# Input: graph.json (graph.sh). Arguments: $platform (windows or embedded), $meta (each repository's `platforms:`
# and `embedded-target:` from its .github/metadata.yaml), $budget (the Swift files one group may build, each
# package counted with every repository it depends on, since each builds from nothing), $most (the most groups),
# $only (names; empty is every package).
#
# A package whose `platforms:` names other platforms only is left out; a package that depends on it is not, since
# such a dependency is declared for its platform only. On Embedded only the atoms and molecules are built. The
# left-out packages are the part "excepted".
#
# Output: {parts: [{id, tested, members, files}]}, the shape record.sh reads. `members` is every repository a
# group's packages depend on, which its job fetches.

def wanted($n):
  ($meta[$n].platforms // "") as $p
  | $p == "" or ($p | split(",") | map(gsub("^ +| +$"; "")) | index($platform)) != null;

(map({key: .name, value: .}) | from_entries) as $by
| def closure($n):
    {found: {($n): true}, queue: [$n]}
    | until(.queue | length == 0;
        .queue[0] as $x | .queue |= .[1:]
        | reduce ($by[$x].deps // [])[] as $d (.; if .found[$d] then . else .found[$d] = true | .queue += [$d] end))
    | .found | keys;
  [ .[] | select($platform != "embedded" or .layer == "atoms" or .layer == "molecules")
        | select(($only | length) == 0 or (.name as $n | $only | index($n)) != null)
        | .name ]
  | map({name: ., closure: closure(.)})
  | map(. + {cost: ([.closure[] | $by[.].files] | add), wanted: wanted(.name)})
  | (map(select(.wanted | not))) as $out
  | (map(select(.wanted)) | sort_by(-.cost, .name)) as $in
  | ((([$in[].cost] | add // 0) / $budget) | ceil | if . < 1 then 1 elif . > $most then $most else . end) as $n
  # The costliest package goes first to the lightest group.
  | (reduce $in[] as $p ([range(0; $n) | {tested: [], members: [], files: 0}];
      (to_entries | min_by(.value.files) | .key) as $i
      | .[$i].tested += [$p.name] | .[$i].members += $p.closure | .[$i].files += $p.cost))
  | map(select(.tested | length > 0))
  | to_entries
  | {parts: (map(.value + {id: ("\($platform)-\(.key + 1 | tostring | if length < 2 then "0" + . else . end)"),
                           members: (.value.members | unique), tested: (.value.tested | sort)})
             + (if ($out | length) > 0 then [{id: "excepted", tested: [$out[].name] | sort, members: [], files: 0}] else [] end)),
     excepted: ($out | map({name, detail: "its .github/metadata.yaml names platforms without \($platform): \($meta[.name].platforms)"}))}
