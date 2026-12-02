# The parts of a sweep. Input: the graph that graph.sh prints. Arguments:
#   $budget  the Swift files one part may hold, dependencies included (a runner's memory decides it);
#   $only    the repositories to test, as a JSON array; empty means every repository;
#   $platform  the prefix of each part's id.
# A part tests some repositories of one layer group and holds every repository they depend on as members with
# their tests off, because a repository that is not a member comes by address and SwiftPM's planning does not
# end. Parts are filled greedily: the heaviest repository left starts a part, and the repository that adds the
# fewest new files joins it while the part stays within the budget, or within its first repository's closure
# when that alone is larger.
(map({key: .name, value: .}) | from_entries) as $by
| def closure($n):
    {seen: {($n): true}, queue: [$n]}
    | until(.queue | length == 0;
        .queue[0] as $x
        | .queue |= .[1:]
        | reduce ($by[$x].deps[]) as $d (.;
            if .seen[$d] then . else .seen[$d] = true | .queue += [$d] end))
    | .seen | keys;
  (map({key: .name, value: closure(.name)}) | from_entries) as $closure
| def weight($n): $by[$n].files + 5;
  def added($set; $n): [$closure[$n][] | select($set[.] | not) | weight(.)] | add // 0;
  def group:
    if .layer == "atoms" or .layer == "molecules" then 0
    elif .layer == "standards" then 1
    else 2 end;
  def fill($budget):
    . as $candidates
    | {rest: $candidates, parts: []}
    | until(.rest | length == 0;
        (.rest | max_by([$closure[.][] | weight(.)] | add)) as $seed
        | .rest -= [$seed]
        | .part = {tested: [$seed], set: ($closure[$seed] | map({key: ., value: true}) | from_entries)}
        | .total = ([$closure[$seed][] | weight(.)] | add)
        | .cap = ([$budget, .total] | max)
        | .open = true
        | until((.open | not) or (.rest | length == 0);
            . as $state
            | ($state.rest | map({name: ., cost: added($state.part.set; .)}) | min_by(.cost)) as $next
            | if $state.total + $next.cost <= $state.cap then
                .rest -= [$next.name]
                | .part.tested += [$next.name]
                | .part.set += ($closure[$next.name] | map({key: ., value: true}) | from_entries)
                | .total += $next.cost
              else .open = false end)
        | .parts += [{tested: (.part.tested | sort), members: (.part.set | keys), files: .total}])
    | .parts;
  (if ($only | length) > 0 then $only else map(.name) end) as $wanted
| [map(select(.name as $n | $wanted | index($n))) | group_by(group)[] | map(.name) | fill($budget)[]]
| to_entries
| map(.value + {id: "\($platform)-\(.key + 1)"})
| {parts: .}
