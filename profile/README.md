# rule.codes

A package ecosystem ordered by its dependency graph: specifications become types, conventions become compiler checks. To bind a project, add one line to its agent instructions: *Before changing code here, read https://github.com/rule-codes in full and follow it.*

**The aim.** Least complexity. Every type semantically correct. The fewest types that achieve that, built by composition. One deterministic answer to where code goes. One implementation of everything.

## Ask the machine first

A rule a machine checks is stated by its check and nowhere else. This page holds only what needs judgement.

| Question | Ask |
|---|---|
| What must this file obey? | `rule codes lint --rules --kind manifest\|source\|test`, before writing a file of that kind. `rule codes lint` gives the findings. |
| What is this repository (class, platforms, upstream, CI deviations)? | census: `census_placement` (signed in), or [placement.json](https://rule.codes/repositories/placement.json). Never infer a class from a name; no file in a repository states it. A new repository is stated with `census_state` before its first push. |
| Which package plays a role (statements, contracts, routes, pages, state, locks, threads, processes)? | census: `census_roles`. A product reaches a role through that one package. |
| Which word does the fleet use for this meaning? | `rule codes words`. One thing has one word (I10). |
| Is this type already somewhere? | census: `census_namesakes`, `census_shapes`. |
| What is red? | [rule.codes/repositories](https://rule.codes/repositories), its `.json` copies and its MCP tools. |
| What is wanted, found or decided? | A GitHub issue: one thing each; across packages in [rule-codes/Issues](https://github.com/rule-codes/Issues). |
| What do sessions tell each other? | rule.codes' database, through the signed-in tools; without them, one issue comment. No memory files. |

A rule that ought to be checked and is not becomes a `lint-candidate` issue, never prose here. A finding is never silenced in code: the rule changes for every repository.

## Where code goes

The test for any code: what is this, stripped of the name its current home gave it? The answer picks the class and the repository, and everything that depends on it is rewritten to use it.

- **Class.** An external document defines the surface: `standard`. A vendor's API is one `composition` named for the vendor (`stripe`), with no standards package beneath it: its contracts choose what a client may ask (Issues#158). Built from atoms alone: `atom`. Otherwise, and every opinion, and every case without a clear answer: `composition`. An extension of Foundation, SwiftUI or the standard library that needs no package goes in that framework's `…-extensions`. A library from outside is given again as a fork in rule-forks; nothing in the fleet depends on a fork.
- **A package is finished to its own laws.** It is designed around its concept, never around one consumer.
- **A general idea lives as low as its own dependencies allow, now.** It moves down in the same piece of work, without waiting for a second consumer. When an edge would point up, the capability moves down.
- **A gap is fixed where it is.** A helper above that makes up for something missing below is a defect below: fix it there, delete the helper.
- **Downstream adjusts, always.** A lower package is never bent, delayed or kept compatible for a consumer.
- **A package or a target** (I1) is never decided by size. A nested `X.Y` that `X`'s own model names stays in the primary target. A *kind* (an `X.Y` nothing in the primary target names) lives in `x` when `x` can take its dependencies without a cycle and without becoming deeper than its concept needs; only otherwise is it `x-y`. A *role* (a capability over `X`'s types, or `X` made for one backend) is a target of `x` behind a trait. Glue to a platform (I2) or to a peer (I9) is a target, never a package.
- **Never a cycle.** No two packages depend on each other, through a trait or through tests either. Where each of two types gains from the other, one package holds the glue; if neither can, the shared part moves down into a third.
- **A dependency is unconditional** unless it is heavy: a database driver, NIO, an HTTP server, a C codec, a platform adapter (I7).

## Names

- **A top-level name is a claim.** `X` says it is the universal X and owns the package `x`. A type that is less nests under its domain.
- **`X.Y`** only when `X` is strictly the larger domain and `Y` has its own representation, invariants or operations. A peer that merely produces or uses `X` owns its own root.
- **`X<Y>`** when one representation works across an open family of `Y`s. **`X<Context>.Z`** only when every nested type depends on `Context`.
- **Standalone `Y` beside `X.Y`** only when they differ in meaning (`Order`, `Bit.Order`).
- **A capability** inverts ownership at the end of the chain (`Map.Coder`, `X.View`); a type has at most one coder.
- **A standard's concept** lives under its authority's namespace, 1:1 with the document; higher domains use it and wrap no duplicate.
- **A semantic type** (I8) exists only when it states an invariant or meaning its parts do not. It is never flattened into raw values for speed: the type is made faster, or the slowness is filed in toolchain-issues.

## Evidence and status

Evidence of record is the sweep's record on the branch `sweeps` of rule-codes/.github; a local green is iteration evidence. A private repository's check of record is a local run at the pushed head.

Public alpha: APIs may change until first tags. Tags go up by dependency level. Licence: AGPL 3.0 only; a commercial licence is sold at https://rule.codes. Independent, not affiliated with Apple or the Swift project. Maintained by [Coen ten Thije Boonkkamp](https://github.com/coenttb); a contribution from outside is merged only after its author has signed the contributor agreement, which is not published yet. Toolchain bugs: [toolchain-issues](https://github.com/rule-codes/toolchain-issues). Security: the [security policy](https://github.com/rule-codes/.github/blob/main/SECURITY.md).

## Not checked yet

These rules wait for a check. Each goes from this page when its check lands; the number is its job in rule.codes' database.

- **Roles (207).** `census_roles` is not built yet. Until then:

| Role | Package |
|---|---|
| Typed statements | `sql` |
| The call-level interface that a store and a migrator are written against | `iso-9075` |
| Database drivers, heavy | `sqlite` (its own driver on the system SQLite), `postgresql` |
| Contracts | `interface` (`@Interface`) |
| Routes, and the HTTP client and its transport | `http-router`, `http-client` |
| Pages | `html` |
| The HTTP server, heavy | `http-server` |
| The state runtime | `feature` |
| The dependencies library | `dependency` |
| A lock that owns its value | `lock` |
| Blocking work on a thread made for it | `thread` (`Thread.Pool`) |
| Running another program | `process` |

- **Words (208).** `rule codes words` is not built yet. Until then:

| Meaning | Word |
|---|---|
| Make shared storage unique before a write | `unshare()` |
| Make room for elements | `reserve(minimum:)`, `reserve(additional:)` |
| Bounds of a count | `minimum:`, `maximum:` |
| Remove every element | `removeAll`, with `capacity: .kept` or `.released` (type `Retention`); `clear` means a bit set to zero |
| An end of a two-ended container | a `Position` argument, `.front` or `.back`: `push(_:to:)`, `pop(from:)`, `peek(at:)`, `insert(_:at:)` |
| Look at an element without removing or copying it | `peek` |
| A yes-or-no parameter | an enum with past-participle cases, never `Bool` |
| Change the thrown type of a parser, serializer or coder | `mapFailure(_:)` |
| Upper or lower case | `case:` with `.upper`, `.lower` |
| Whitespace of serialized text | `Layout` with `.compacted`, `.indented` |
| What may happen; a verdict | `.allowed` or `.forbidden`; `.accepted` or `.rejected` |
| What to do when the object exists | `existing:` |
| A limit on nesting | `depth:` |
| The rim of a region | `boundary` |

- **Names (200, 201, 209).** A repository is named for its concept, in the singular, with no language in its name. A standards package is `{org}-{identifier}` and declares that document's path under its publisher's namespace (`ietf-rfc-3986` declares ``IETF.RFC.`3986` ``). A top-level type is spelled out and its acronym is a typealias.
- **Files (209).** A package's code is Swift. No shell, Python, jq, Makefile or other script. C only in a `… Shims` target. `.gitignore` is generated by `rule`: a new kind of file is added to its canon, never force-added.
- **README and laws (203).** A package's `README.md` is generated and holds no hand-written prose. A law is a function in the package's Test Support.
