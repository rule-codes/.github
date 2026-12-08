# rule.codes

A package ecosystem ordered by its dependency graph: specifications become types, conventions become compiler checks. To bind a project to rule.codes, add one line to its agent instructions (`CLAUDE.md`, `AGENTS.md`): *Before changing code here, read https://github.com/rule-codes in full and follow it.*

**The aim.** Least complexity. Every type semantically correct. The fewest types that achieve that, built by composition. One deterministic answer to which repository, target and product code goes in. One implementation of everything.

## Where each fact lives

Each fact has one source. This page holds only what no other source states.

| Fact | Source |
|---|---|
| A rule a machine checks | The check. `rule codes lint --rules --kind manifest\|source\|test` prints every lint rule with an example; read it before writing a file of that kind. `rule codes lint` gives the findings; a finding names its rule. |
| What a repository is, and its CI deviations | census's inventory in rule.codes' database: its class, README family, platforms, Embedded target, a fork's upstream and the version it matches, and `ci`. A public repository's are at [rule.codes/repositories/placement.json](https://rule.codes/repositories/placement.json); every repository's are given by the signed-in tool `census_placement` and written with `census_state`, which a new repository gets before its first push. No file in a repository states them. Never infer a class from a name. |
| A package's depth | Computed from the manifests by census; written down nowhere. |
| How to use a package | Its `README.md`. |
| What is red, per repository, platform and commit; lint counts | [rule.codes/repositories](https://rule.codes/repositories), with `.json` copies and MCP tools at `https://rule.codes/repositories/mcp`. |
| When and how CI runs | The workflows in [rule-codes/.github](https://github.com/rule-codes/.github/tree/main/.github/workflows). |
| What is wanted, found or decided | A GitHub issue (see State). |
| What sessions tell each other | rule.codes' database, through the signed-in MCP tools at `https://rule.codes/coordination/mcp` (see State). |
| Which organization holds a repository, and its class | census's inventory in rule.codes' database: the public repositories at [rule.codes/repositories](https://rule.codes/repositories), every repository through the signed-in tools. |
| Licence | Each repository's `LICENSE.md` (AGPL 3.0 only). A commercial licence is sold at https://rule.codes. |

## Classes and depth

Every library that is not law is in the one organization [rule-codes](https://github.com/rule-codes), except the forks and the pre-rule.codes libraries below; law and legal code is at rule.law. The public repositories are the fleet. An organization holds its own products, and Coen's own products are in coenttb.

**Pre-rule.codes.** A coenttb library on its way to rule-codes: experimental, in development, or private for a reason. It follows every rule here, its README's first lines name where it goes and what blocks the move, and nothing in the fleet depends on it: when one is needed, it moves first.

A library states what it is with `class:`:

| Class | Holds |
|---|---|
| `atom` | What must exist, and what is built from it alone: buffers, memory, async, parsing, trees |
| `standard` | What is specified externally: RFC, ISO, W3C, WHATWG, and vendors' documents |
| `composition` | What composes beyond that, and every opinion: I/O, filesystem, HTML, CSS, PDF, networking |
| `extensions` | An extension of one framework that depends on no package (below) |
| `control` | Policy, CI and tooling: `rule`, `.github`, `Issues`, `toolchain-issues` |

A class says what a package is, never where it sits. Products, hosts, houses, films and forks state their own classes; the lint picks its rules by class alone.

**Choosing a class.** Can you point to an external spec, man page or SDK document that defines this surface? Yes: `standard`. No: `atom` if it is built from atoms alone, `composition` otherwise. A library whose own model needs a package outside rule.codes, or a framework that only some platforms have, is a composition; swift-syntax in a macro target is no such package. An extraction without a clear answer is a composition.

**Depth.** Where a package sits is its depth: 0 when it depends on no package of the fleet, otherwise one more than its deepest dependency. Test targets do not count, and packages that depend on each other (I9) share one depth. Depth follows from the edges, so no edge points up and none is checked for direction. What the fleet still refuses: a public package that depends on a private one, a fleet package that depends on a fork, and targets that form a cycle.

**Extensions.** `foundation-extensions`, `swiftui-extensions` and `standard-library-extensions` each extend one framework and depend on no package. An extension of Foundation, SwiftUI or the standard library that needs no rule.codes package goes there; each keeps its module, and `Foundation Extensions` may import Foundation.

**Forks.** A library from outside whose API other code is written against is given again, as a drop-in replacement over the fleet, by a fork in [rule-consortium](https://github.com/rule-consortium). A fork depends on the fleet; nothing in the fleet depends on a fork, knows of one or is shaped for one. census's inventory states its class `fork`, and the rules its upstream's names break do not apply to it ([Issues#144](https://github.com/rule-codes/Issues/issues/144)); every other rule does.

**One package per role.** A product reaches each role through the one package that plays it:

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

**Private before launch.** A repository may be private until its vertical is ready to show. It follows every rule here; hosted CI skips it, so its check of record is a local run at the pushed head.

## Names

- A repository is named for its concept and for no language, in the singular: `buffer`, not `swift-buffer` or `buffers`.
- A standards package is `{org}-{identifier}` and declares that document's path under the publisher's namespace (`ietf-rfc-3986` declares ``IETF.RFC.`3986` ``). Where the organization and the standard share a name it is said once (`iso-9945`). Where no standards body exists the publisher's domain is the organization (`msgpack-org-messagepack`); a vendor's document follows the same pattern (`intel-sdm`). The package named for an organization (`ietf`) declares only its namespace. One spec with two designations (IEEE 1003.1 is ISO/IEC 9945) is split by surface. No `-standard` suffix.
- A concept that several documents share (`URI`, `Time`) is a composition `{concept}`; a standards package uses its own document's type.
- **Package and path match 1:1.** `x` owns `X`; `x-y` owns `X.Y` and depends on `x`; `x-y-z` owns `X.Y.Z`. A package declares the path its name claims. A dotted path is declared in one package only; a typealias at a path another package owns is a second declaration. `x-y` is never glue between `x` and `y` (I9).
- **A composition named for a publisher or a document** may extend the namespace that a lower standards package of that publisher declares, and what it declares under that namespace is the path its name claims: `lettermint` holds `Lettermint.Sender` beside `lettermint-co-api`'s `Lettermint`, `yaml` holds `YAML`'s parser beside `yaml-org-yaml`, and `html` is a layer of ``WHATWG.HTML`` (Issues#125, Issues#119).
- **A top-level name is a claim.** A top-level type `X` says it is the universal X and owns the package `x`; a type that is less nests under its domain (`Motion.Scene`). A top-level type is spelled out and its acronym is a typealias (`DNS`). A kind of quantity is a root when its plain name means that one quantity everywhere (`Mass`, `Pressure`); one whose name needs a qualifier nests under its family (`Modulus.Young`, `Moment.Inertia`); a root whose bare name is first read as something else (a person's name) is renamed or nested.
- **`X.Y`** nests only when `X` is strictly the larger domain (`Y` is a `X`, or a direct part of `X`) and `Y` has its own representation, invariants or operations (`Buffer.Linear`, `Color.Oklab`). A peer that merely produces or uses `X` owns its own root (`Watercolor`, `Story`).
- **`X<Y>`** parameterises when one representation and algorithm works across an open family of `Y`s (`Vector<N, Scalar>`, `Interval<Bound>`).
- **`X<Context>.Z`** curries ambient parameters on an uninhabited `enum` only when every nested type and typealias depends on `Context` (`Geometry<Scalar, Space>.Size<2>`). Where any sibling is independent of it, `X` stays a non-generic `enum` root (`Story.Script<Scene, Theme>` beside `Story.Stage`). A generic value struct may still nest `Self.Error`.
- **A standard's concept** lives under its authority's namespace, 1:1 with the specification document (`W3C.CSS`, ``ISO.`9945` ``); higher domains use it directly and wrap no duplicate.
- **A capability** inverts ownership at the end of the noun chain (`Radix.Formatter`, `Map.Coder`, `X.View`), with only its own support types (`.Error`, `.Options`, `.Context`) beneath it. A type `X` has at most one coder, `X.Coder`.
- **Standalone `Y` and nested `X.Y`** coexist only when semantically distinct: `Y` the generic concept, `X.Y` the `X`-specific one (`Order` and `Bit.Order`).

## What moves where

The test for any code: what is this, stripped of the name its current home gave it? The answer picks the class and the repository, and everything that depends on it is rewritten to use it.

- **A package is finished to its own laws.** It is designed around the concept it names, never around one consumer. No app, product or higher package shapes a lower one.
- **A general idea lives as low in the graph as its own dependencies allow, now.** Its place follows its essence, never the current edges or home. A general concept inside a higher package (an exact rate, a floor, a PSNR) moves down in the same piece of work, without waiting for a second consumer. When an edge points up, the capability moves down; the consumer never lifts. This is about where existing code lives, not about building what nothing uses yet.
- **A gap is fixed where it is.** Every capability has one owner. A helper in a higher package that makes up for something missing below is a defect in the lower package: file it there, fix it there, delete the helper.
- **Downstream adjusts, always.** When a lower package improves, every package above is rewritten to use it, breaking its own API where needed. A lower package is never bent, delayed or kept compatible for a consumer.

## A package

By id. Where a lint rule states the whole rule, only its name is given.

| Id | Stated by the lint rule |
|---|---|
| I1 targets | `stratum target` (a position in a stack is never a target), `empty target` |
| I2 platform glue | `platform framework import`. The adapter holds no general logic; whatever is general moves down. A library whose own model is the framework is a composition. A target whose code needs two platform frameworks at once is named for both (`Motion SwiftUI AppKit`). |
| I3 Foundation | `foundation import`, `architecture foundation type`, `foundation integration leaf target`. A glue target handed a Foundation type by a framework's API keeps it at that edge. |
| I4 products | `no primary target`, `product name` |
| I5 Test Support | `test support dependency`. It holds what other packages' tests need: builders, invented fixtures as values, the package's laws as functions. A helper copied into two packages' tests belongs in the Test Support of the package it exercises. |
| I6 kinds of target | `target kind`. A dynamic library's reason is among the README's laws. A tool people run is its own package. |
| I7 gating | `untraited partial dependency`, `default trait`, `heavy dependency`, `trait conditional product dependency` |

What the lint does not decide:

- **I1, a package or a target.** Never decided by size or by waiting for a second consumer.
  - A nested type `X.Y` that `X`'s own model names (other types in the primary target store, take or return it) stays in the primary target (`Motion.Take`, `Tempo.Meter`).
  - A **kind** is an `X.Y` that nothing in the primary target names and that has its own representation, invariants or operations. It lives in `x` when `x` can take its dependencies, unconditionally or behind a trait, without a cycle and without making `x` deeper than its own concept needs (`Buffer.Linear`, `Calendar.Gregorian`). Only otherwise is it a package `x-y`: when it needs a package that `x` itself does not (`acoustics-room` needs a standard; `acoustics` is an atom), or, while [toolchain-issues#1](https://github.com/rule-codes/toolchain-issues/issues/1) is open, when folding it would make users of `x` resolve packages they do not otherwise reach (`hash-table`).
  - A **role** is a capability over `X`'s own types (`Picture.Coder` in `Picture Coder`) or one of `X`'s types made for one backend (`Picture.Renderer` in `Picture Metal`). It is a target of `x`, with a trait named for the package the role needs gating what only it needs. It is a package `x-y` only when what it needs depends on `x`, or would make `x` deeper than its own concept needs (`Shader.Compiler`).
  - Platform glue (I2) and glue to a peer (I9) are targets. Anything else stays in the primary target. A macro's implementation folds into its macro target. In a specification package a target is one module or part of the specification.
- **I7, gating.** In a package with one main product a dependency is unconditional unless it is heavy (a database driver, NIO or an HTTP server, a C codec, an adapter over a platform framework). A light rule.codes dependency is never gated only to shorten a consumer's graph.
- **I8, semantic types.** A type exists only when it states an invariant or a meaning its parts do not; a second type with the same meaning is a duplicate. In a specification package a field has its own type when the specification gives it a grammar, a range, a unit or a fixed set of values. A semantic type is never flattened into raw scalars, arrays or tuples for speed: the type is made faster, or the slowness is filed in [toolchain-issues](https://github.com/rule-codes/toolchain-issues), and tests are made faster by doing less work.
- **I9, glue between peers.** Code that makes one package's type work with another's is a target in the package whose type gains it, named for both (`Story Watercolor`), behind a trait named for the other package. Where one package already depends on the other, the target lives in the one that depends. Where each type gains from the other, one package holds all of it; the other may still depend on it, so the two packages depend on each other while no targets form a cycle. Glue is never a package of its own.
- **I10, words.** One thing has one word across the fleet.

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

A nested name need not be unique: two types may each nest a `Layout`.

- **I11, allocations.** A package's allocation counts are generated from its public interface by `rule codes allocations --count`, run from a scratch package outside it, and never committed; census's `allocations` check runs it. A call the tool cannot construct is written by hand under the package's `Tests/Allocations`, outside its manifest. The default count is 0, or 1 for a call that returns a string, array, set, dictionary or class instance. A higher count is stated only when the allocations happen inside a platform framework the call exists to drive (an image renderer, a PDF render, AttributedString's markdown parser) and no rule.codes code could avoid them: the reason stands beside the number, which is a round ceiling (1,000 or 10,000), never the measured count plus a margin.

## A repository

- **Prose** is one `README.md` per package (the root's and each nested package's), written as the guide an agent reads before using the code. It repeats nothing `Package.swift`, census's inventory or `LICENSE.md` says. Besides it: `LICENSE.md`, the community-health files in `.github`, DocC catalogs, test fixtures.
- **`.gitignore`** is generated by `rule` from a canon per repository class, as a whitelist. A new kind of file is therefore untracked and `git status` does not show it: add the kind to the canon, never force-add.
- **Files.** A package's code is Swift. Beside it: its prose, `Package.swift`, `.gitignore`, `.spi.yml`, the YAML under `.github`, and data that Swift reads (a fixture, a snapshot, a schema's `Migrations.lock`). No shell, Python, jq, Makefile or other script: what a script did is a Swift command in the product that owns its values, or a test. C only in a `… Shims` target; vendored C only in sqlite. A product also tracks its `Dockerfile`, its `release.sh` and the `Package.resolved` its release writes. A workflow's step calls a command and holds no logic.

## Evidence

Each package repository carries one generated `ci.yml`: the package alone on Linux, every trait on. The sweeps in rule-codes/.github check the fleet as one, per platform, and post each record to rule.codes.

Evidence of record is the sweep's record on the branch `sweeps` of rule-codes/.github; rule.codes repeats it. A lint finding makes a repository red once that repository has reached zero findings, and never before. A finding is never silenced in the code: a case that would want it changes the rule for every repository. A local green or a local `rule codes lint` is iteration evidence.

## State

- **GitHub holds what people read.** An issue holds one thing that is wanted, found or decided, labelled `decision`, `lint-candidate` or `later` where they fit. Work on one package is an issue on that package; work that crosses packages is an issue in [rule-codes/Issues](https://github.com/rule-codes/Issues). A goal is an issue of type `Goal` with its work as sub-issues. A private project holds which issues are steered by and nothing else: every open issue is a member, except the issues of `toolchain-issues`.
- **rule.codes' database holds what sessions tell each other**: the jobs of a fan-out, who holds each job, each job's report, the state of long work. It is reached only through the signed-in tools; a session without them writes one issue comment.
- No memory files, handover notes or local ledgers.
- A rule that ought to be checked and is not becomes a `lint-candidate` issue in rule-codes/Issues, never prose here.
- A toolchain bug goes to [rule-codes/toolchain-issues](https://github.com/rule-codes/toolchain-issues), with its form. Security reports follow the [security policy](https://github.com/rule-codes/.github/blob/main/SECURITY.md).

## Status

Public alpha: APIs may change until first tagged releases. Tags go up by dependency level: a package is tagged after every rule-codes package it depends on. No deprecated forwarder stays into a tag. Independent, not affiliated with Apple or the Swift open-source project. Maintained by [Coen ten Thije Boonkkamp](https://github.com/coenttb); a contribution from outside is merged only after its author has signed the contributor agreement, which is not published yet.
