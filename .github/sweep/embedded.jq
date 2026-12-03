# embedded.jq: the library targets the Embedded sweep builds, one name a line, from `swift package dump-package`.
#
# Every regular target that can be freestanding: not one that integrates Foundation or the standard library's
# Codable (its name ends in "Integration"), not test support (its name ends in "Test Support", or it lives under
# Tests/), and not one that depends, directly or through targets of its own package, on a macro target or on
# swift-syntax. Those need what Embedded Swift lacks; swift-syntax itself does not compile in Embedded Swift.
# package.sh then leaves out a target whose sources import Testing or XCTest, which this file cannot see.

def syntax_product: test("^(SwiftSyntax.*|SwiftCompilerPlugin|SwiftDiagnostics|SwiftParser.*|SwiftOperators|SwiftBasicFormat|SwiftIDEUtils|SwiftRefactor|SwiftLexicalLookup|SwiftIfConfig|SwiftWarningControl)$");

(.targets | map({key: .name, value: .}) | from_entries) as $by

# A target is out when it is a macro or one of its dependencies is out. SwiftPM refuses cycles between targets.
| def out($name):
    $by[$name] as $t
    | $t != null and ($t.type == "macro" or any($t.dependencies[]?;
        if .target then out(.target[0])
        elif .product then (.product[1] | ascii_downcase) == "swift-syntax" or (.product[0] | syntax_product)
        elif .byName then (if $by[.byName[0]] then out(.byName[0]) else .byName[0] | syntax_product end)
        else false end));

.targets[] | select(.type == "regular")
| select((.path // "") | startswith("Tests") | not)
| .name
| select(test("(Integration|Test Support)$") | not)
| select(out(.) | not)
