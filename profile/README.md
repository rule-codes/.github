# rule.codes

A layered package ecosystem: specifications become types, conventions become compiler checks, and one discipline runs from the smallest buffer to a PDF renderer. This page is the entry point for people and agents alike. To bind a project to rule.codes, add one line to its agent instructions (`CLAUDE.md`, `AGENTS.md`): *Before changing code here, read https://github.com/rule-codes in full and follow it.*

Every rule a machine can check lives in that check, not here: the lint rules in [rule](https://github.com/rule-codes/rule), `rule codes ci -- package validate` over the package graph, SwiftPM and the compiler, and GitHub's own settings and rulesets. A finding names its rule. What follows is what no check can say.

## The aim

Least complexity. Every type semantically correct. The fewest types that achieve that, built by composition. A public API that is reduced, decomposed and composed. One deterministic answer to which organization, repository, target and product code goes in. One implementation of everything.

## One organization, two domains

rule.codes holds code that is not law: atoms, standards, compositions and the tools that govern them, all in the one organization [rule-codes](https://github.com/rule-codes). Law and legal code is at rule.law. The public repositories of rule-codes are the fleet.

Each repository states its layer in its own `.github/metadata.yaml` (`layer:`); never infer a layer from a package name. A repository that deviates from the uniform CI says so in the same file (`platforms:`, `embedded-target:`, `ci:`).

| Layer | `layer:` | Holds |
|---|---|---|
| 1 Atoms | `atoms` | What must exist, and what is built from it alone: buffers, memory, async, parsing, trees |
| 2 Standards | `standards` | What is specified externally: RFC, ISO, W3C, WHATWG, and vendors' documents |
| 3 Compositions | `compositions` | What composes beyond that, and every opinion: I/O, filesystem, HTML, CSS, PDF, networking |
| Control | `control` | Policy, CI and tooling, and no layer: `rule`, `.github`, `Issues`, `toolchain-issues`, `documentation` |

A repository is named for its concept and for no language: `buffer`, not `swift-buffer`. One repository may come to hold the same package in more than one language, Swift and Rust for example.

A standards package is named for its publisher and its document, `{org}-{identifier}`, and declares that document's path under the publisher's namespace (`ietf-rfc-3986` declares ``IETF.RFC.`3986` ``). Where the organization and the standard share a name it is said once (`iso-9945`); where no standards body exists the publisher's domain is the organization (`msgpack-org-messagepack`). A vendor's document follows the same pattern (`intel-sdm`). The package named for an organization (`ietf`) declares only its namespace. A concept that several documents share (`URI`, `Time`) is no standards package: its type is declared in a composition `{concept}`, and a standards package uses its own document's type. The `-standard` suffix is retired. One spec can carry two designations (IEEE 1003.1 is ISO/IEC 9945); such packages split the spec by surface and are not duplicates.

The code was developed as Swift Institute, in the organization [swift-institute](https://github.com/swift-institute) and eighteen others. Those repositories are archived there, with their history.

## Placement and direction

Can you point to an external spec, man page or SDK document that defines this surface? Yes: layer 2. No: layer 1 if it is built from atoms alone, layer 3 otherwise. A library whose own model needs a package outside rule.codes, or a framework that only some platforms have, is layer 3. swift-syntax in a macro target is no such package, and an adapter in a target of its own is platform glue (I2), at whatever layer its package sits. An extraction without a clear answer is a composition.

Dependencies point down: atoms on atoms; standards on atoms and standards; compositions on anything; products, which live outside rule.codes, on all of it. The lower a package sits, the more it is perfected on its own terms, and everything above it bends to fit. What the check cannot decide:

- **A package is finished to its own laws.** It is designed around the concept it names, never around what one consumer needs. No app, product or higher package shapes a lower one.
- **A general idea lives at the lowest layer its dependencies allow, now.** Layer follows essence, never the current edges or the current home. When part of a higher package is a general concept (an exact rate, a floor, a PSNR), it moves down in the same piece of work; waiting for a second consumer is deciding from downstream. When an edge points up, the capability moves down; the consumer never lifts. This is about where existing code lives, not about building what nothing uses yet.
- **A gap is fixed where it is.** Every capability has one owner; everything else composes it. A helper in a higher package that makes up for something missing below is a defect in the lower package: file it there, fix it there, then delete the helper.
- **Downstream adjusts, always.** When a lower package improves, every package above is rewritten to use it, breaking its own API where that is needed. A lower package is never bent, delayed or kept compatible for a consumer.
- **A top-level name is a claim.** A top-level type `X` says it is the universal X, and so owns the package `x`. A type that is less than that nests under the domain it belongs to (`Motion.Scene`, not `Scene`). A top-level type is spelled out in full, and its acronym is a typealias (`DNS`). A kind of quantity is a root when its plain name means that one quantity everywhere (`Mass`, `Pressure`, `Stress`). A kind whose name needs a qualifier nests under its family (`Modulus.Young`, `Moment.Inertia`), and a root whose bare name is first read as something other than the quantity (a person's name, as in Poisson's ratio) is renamed or nested.
- **Type phrasing follows domain size, uniformity and ownership.**
  - Package ownership matches the dotted path 1:1: `x` owns `X`, a package `x-y` owns `X.Y` (depending down on `x`), and `x-y-z` owns `X.Y.Z` (depending down on `x-y`). I1 says which `X.Y` has a package and which stays in `x`. A package name means nothing else: `x-y` is never glue between `x` and `y` (I9). A package declares the path its name claims; one that only extends a type another package declares is a finding. A package name is singular: a plural package folds into its singular. A dotted path is declared in one package only, and a typealias at a path another package owns counts as a second declaration.
  - `X.Y` nests only when `X` is strictly the larger domain (`Y` *is a* `X`, or *is a direct part of* `X`) and `Y` has its own representation, invariants or operations (`Buffer.Linear`, `Async.Semaphore`, `Color.Oklab`). A peer medium or orchestrator that merely produces or uses `X` owns its own root (`Watercolor`, `Story`), never `X.Y`.
  - `X<Y>` parameterises when one uniform representation and algorithm works across an open or polymorphic family of `Y`s (`Vector<N, Scalar>`, `Interval<Bound>`, `Coordinate<Space>`).
  - `X<Context>.Z` curries ambient parameters on an uninhabited namespace `enum` only when every nested type and `typealias` depends on `Context` (`Geometry<Scalar, Space>.Size<2>`, `Optic<Whole, Part>.Isomorphism`). Where any sibling is independent of `Context`, `X` stays a non-generic `enum` root (`Story.Script<Scene, Theme>` beside `Story.Stage`). A generic value struct may still nest `Self.Error` (`Matrix<Rows, Columns, Scalar>.Error`).
  - A concept defined by a published standard lives canonically under its authority's dotted namespace, 1:1 with the authoritative specification document (`W3C.Compositing`, `W3C.CSS`, `W3C.PNG`, `WHATWG.HTML`, ``ISO.`9945` ``, ``IETF.RFC.`1035` ``, ``IEC.`61966` ``); higher domains use it directly rather than wrapping a duplicate.
  - A higher-layer capability inverts ownership at the end of the noun chain (`Radix.Formatter`, `Byte.Size.Formatter`, `Map.Coder`, `Predicate.Parser`, `X.View`) so dependencies still point down, with only capability-internal support types (`.Error`, `.Options`, `.Context`) beneath it. A type `X` has at most one coder, `X.Coder`, declared once.
  - Standalone `Y` and nested `X.Y` coexist only when semantically distinct, with `Y` the generic concept and `X.Y` the `X`-specific one (`Order` and `Bit.Order`, `Line` and `ASCII.Line`, `Vector` and `CPU.Vector`).
- **Platform glue holds no general logic.** An adapter over a platform framework (AppKit, AVFoundation) is a target of its own in the package whose type it adapts, at whatever layer that package sits (I2). A library whose own model is the framework is a composition. Whatever in either is general moves down.
- A same-layer edge must be an essential semantic prerequisite and push no higher-layer policy down. Glue behind a trait (I9) is the one optional same-layer edge.

The test for any piece of code: what is this, stripped of the name its current home gave it? The answer picks the layer, the layer picks the repository, and everything above is rewritten to use it.

**Private before launch.** A repository in rule-codes may be private until its vertical is ready to show. It follows every rule here; hosted CI skips it, so its check of record is a local run at the pushed head. A public package never depends on a private one.

## A package

What no check decides yet, by id; each lint candidate is an issue in [rule-codes/Issues](https://github.com/rule-codes/Issues).

- **I1, a package or a target.** A nested type `X.Y` that `X`'s own model names stays in the primary target: other types there store it, take it or return it (`Motion.Take`, `Tempo.Meter`). A nested type `X.Y` that nothing in the primary target names, and that has its own representation, invariants or operations, is a kind of `X` beside that model. A kind lives in `x` when `x` can take its dependencies, unconditionally or behind a trait, at the same or a lower layer and without a cycle (`Buffer.Linear`, `Calendar.Gregorian`, `Recursion.Catamorphism`); only otherwise is it its own package `x-y`. While SwiftPM cannot keep a trait-gated dependency out of a consumer's graph ([toolchain-issues#1](https://github.com/rule-codes/toolchain-issues/issues/1)), a kind also stays its own package when folding it would make users of `x` that do not use the kind resolve packages they do not otherwise reach (`hash-table`); once that limit is lifted, it folds behind a trait. A kind that needs a standards package while `x` sits below the standards is such a package (`acoustics-room`). A role of `X` is a target of `x`: a capability over `X`'s own types (`Picture.Coder` in `Picture Coder`, `Sound.File` in `Sound File`), or one of `X`'s own types made for one backend (`Picture.Renderer` in `Picture Metal`), with a trait, named for the package the role needs and `X` lacks, gating what only that role needs (I7). A role is its own package `x-y` only when it needs a layer above `x` (`Shader.Compiler`). Platform glue (I2) and glue to a peer (I9) are targets too. Anything else stays in the primary target. A stratum, a position in a stack (`… Core`, `… Primitive`), is never a target, and a macro's implementation folds into its macro target. A target that declares nothing goes; one that declares only the namespace its package's name claims (`IETF` in ietf) stays. In a specification package a target is one module or part of the specification. Never decided by waiting for a second consumer, and never by size.
- **I2, platform glue.** An adapter over a platform framework (AppKit, UIKit, SwiftUI, AVFoundation, ScreenCaptureKit) is its own target, named for the adapter and conditional on the platform. The primary target never imports one, and the adapter holds no general logic (Issues#6).
- **I3, Foundation.** No main target imports Foundation or uses its types. Foundation enters through a `… Foundation Integration` target. A glue target handed a Foundation type by a framework's own API keeps it at that edge and works in rule.codes types.
- **I4, products.** A package has one primary target and one primary product named for it (kernel gives `Kernel`), holding the concept the name claims. Every other product is that name plus a role in words (`Motion Encoding`).
- **I5, Test Support.** `<Thing> Test Support` holds what other packages' tests need: builders, invented fixtures as values, and the package's laws as functions. It depends on its own targets and other Test Support products only, and only test targets depend on it. A helper copied into two packages' tests belongs in the Test Support of the package it exercises (Issues#7).
- **I6, kinds of target.** A package holds library targets and their tests, plus only these: a C target named `… Shims` with no logic; a dynamic library product where the mechanism needs one, with the reason among the README's laws; an executable target as a test fixture that no product vends. A tool people run is its own package (Issues#8).
- **I7, gating.** In a package with one main product a dependency is unconditional unless it is heavy (a database driver, NIO or an HTTP server, a C codec, an adapter over a platform framework): that sits behind a trait or in a target of its own. A light rule.codes dependency is never gated only to shorten a consumer's graph. In a package with several main products, a dependency that only a secondary product needs sits behind a trait, light or not; the `untraited partial dependency` check decides. No package declares default traits: each consumer names the traits it uses (the `default trait` check). While SwiftPM cannot resolve one package requested with two trait sets (toolchain-issues#1), a product dependency of a trait's target must be unconditional; the trait still gates that target's source.
- **I8, semantic types.** A type exists only when it states an invariant or a meaning its parts do not; a second type with the same meaning is a duplicate. In a specification package a field has a type of its own when the specification gives it a grammar, a range, a unit or a fixed set of values. A semantic type (`Vector<3, Scalar>`) is never flattened into raw scalars, arrays or tuples for speed. When a profile blames the type, the type itself is made faster, or the slowness is filed as a toolchain issue in [rule-codes/toolchain-issues](https://github.com/rule-codes/toolchain-issues), and tests are made faster by doing less work.
- **I9, glue between peers.** Code that makes one package's type work with another's (a conformance, a conversion, an extension) is a target in the package whose type gains it, named for both (`Story Watercolor`), behind a trait named for the other package. Where that edge would point up a layer, the target lives in the higher package. Two packages never hold glue to each other: where each type gains from the other, one package holds all of it. Where glue needs it, the other package may still depend on the one that holds it: the two packages then depend on each other while no targets form a cycle, the one package cycle allowed. Glue is never a package of its own.

- **I10, words.** One thing has one word across the fleet. A count takes `Cardinal`, a position `Ordinal` or `Index<T>`, never `Int` and never a generic `BinaryInteger` that still accepts one; a mathematical operand (a root's degree, a rotation) may be generic. Shared storage is made unique by `unshare()`. `reserve(minimum:)` and `reserve(additional:)` mean capacity and nothing else. Bounds are labelled `minimum:` and `maximum:`. A choice between keeping and releasing capacity is one enum with the cases `.kept` and `.released`, and a `Bool` parameter becomes an enum with past-participle cases. An end is an argument (`push(_:to:)`, `pop(from:)`), not an accessor. A thrown type is a `Failure`, and its transform is `mapFailure`. A hoisted name joins its words after the two underscores (`__MagnitudeScalar`).

## A repository

- **Prose:** prose is one `README.md` per package: the root's, and each nested package's. Besides it: `LICENSE.md`, an organization's community-health files in its `.github` repository, DocC catalogs, and test fixtures. A README is written as the guide an agent reads before using the code. It says what the code alone does not, and repeats nothing `Package.swift`, `metadata.yaml` or `LICENSE.md` already says.
- **`.gitignore`:** generated by `rule` from a canon per repository class. It is a whitelist: `/*` ignores everything at the root, then `!/Sources`, `!/Tests`, `!/Package.swift` and the few other tracked entries come back, and inside `Sources` only Swift files and DocC catalogs do. Generated and tool state such as `Package.resolved` and `.build`, and stray Markdown, is never tracked because nothing un-ignores it. The cost is silence: a new kind of work is untracked and `git status` does not show it. Add that kind to the canon; never force-add it.

## CI and evidence

Each package repository carries one generated `ci.yml` that calls the reusable `swift-ci.yml` in [rule-codes/.github](https://github.com/rule-codes/.github): the package alone on Linux, every trait on, its build and its tests, on each push and pull request. It catches what only a package built alone shows: a dependency it forgot to declare, a fault of its own set of traits.

The fleet is checked as one by the sweeps in rule-codes/.github. A sweep reads the head of `main` of every public repository once, builds and tests them with `rule codes compose` in parts on GitHub's free hosted runners, and keeps one issue, "<repository> is red on <platform>", for each red repository, closed by the first sweep that finds it green. Linux and macOS sweep after pushes; the Linux sweep also lints every repository whose head moved (`rule codes ci -- source` and `package validate`; a finding never makes a repository red). Windows, Embedded, Linux in the release configuration and Linux with default traits sweep once a day. rule.codes starts census's reader after each push, and each run of it that ends starts the sweeps. A repository whose `.github/metadata.yaml` names `platforms:` is tested only on those.

Evidence of record is the sweep's record on the branch `sweeps` of rule-codes/.github and its issues. A local green or a local `rule codes lint` is iteration evidence.

## State

GitHub is the only state outside the code: issues, labelled `decision` or `lint-candidate` where they fit, and a private project. No memory files, handover notes or local ledgers. A rule that ought to be checked and is not becomes a `lint-candidate` issue in [rule-codes/Issues](https://github.com/rule-codes/Issues), never prose here. Work that crosses packages is an issue there too; work on one package is an issue on that package. A toolchain bug is recorded in [rule-codes/toolchain-issues](https://github.com/rule-codes/toolchain-issues), with its Toolchain bug form. Security reports follow the [security policy](https://github.com/rule-codes/.github/blob/main/SECURITY.md).

## Local builds

- Standalone package work: SwiftPM in the package directory (`swift build`, `swift test`).
- App work, or a package change proven through an app: that app's `.xcworkspace` through Xcode's own tools, with local package checkouts referenced by the workspace.
- A change that spans packages: one workspace that holds their local checkouts, built once. A member is not built a second time in its own folder.

## Status

Public alpha. Packages land repository by repository, and APIs may change until first tagged releases. rule.codes is an independent open-source project, not affiliated with Apple or the Swift open-source project. Maintained by [Coen ten Thije Boonkkamp](https://github.com/coenttb); a contribution from outside is merged only after its author has signed the contributor agreement, which is not published yet.

## License

Packages are licensed under the GNU Affero General Public License, version 3 only; each repository's `LICENSE.md` is the authority for that repository. A commercial licence is sold at https://rule.codes.
