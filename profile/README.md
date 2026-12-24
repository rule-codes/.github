# rule.codes

A shared codebase to build on: open Swift packages, from the smallest type to a server, made to work together. A standard is a type, and one concept has one home. To bind a project, add one line to its agent instructions: *Before changing code here, read https://github.com/rule-codes in full and follow it.*

**Four parts.** The nucleus (atoms, standards, compositions) is in rule-codes. A library from outside, given again over the nucleus, is a fork in rule-forks. A vendor's API is an interface in rule-interfaces. A thing sold as a service is a product in rule-works. No package in rule-codes depends on a package of another organization, except swiftlang/swift-syntax for macros. Nothing depends on a fork. Nothing in rule-codes, rule-forks or rule-interfaces depends on a product.

**The aim.** Least complexity. Every type semantically correct. The fewest types that achieve that, built by composition. One deterministic answer to where code goes. One implementation of everything.

## Ask the machine first

A rule a machine checks is stated by its check and nowhere else. This page holds only what needs judgement.

| Question | Ask |
|---|---|
| What must this file obey? | `rule codes context`, before writing: the judgement texts that fit and the lint rules for the files you name or have changed. `rule codes lint` gives the findings. |
| What is this repository (class, platforms, upstream, CI deviations)? | census: `census_placement` (signed in), or [placement.json](https://rule.codes/repositories/placement.json). Never infer a class from a name; no file in a repository states it. A new repository is stated with `census_state` before its first push. |
| Which package plays a role (statements, contracts, routes, pages, state, locks, threads, processes)? | census: `census_roles`. A product reaches a role through that one package. |
| Which word does the fleet use for this meaning? | `rule codes words`. One thing has one word (I10). |
| Is this type already somewhere? | census: `census_namesakes`, `census_shapes`. |
| Does the fleet already have a function for this? | census: `census_declarations`, with one or more words of its name or signature. |
| What is red? | [rule.codes/repositories](https://rule.codes/repositories), its `.json` copies and its MCP tools. |
| What is wanted, found or decided? | A GitHub issue: one thing each; across packages in [rule-codes/Issues](https://github.com/rule-codes/Issues). |
| What do sessions tell each other? | rule.codes' database, through the signed-in tools; without them, one issue comment. No memory files. |

**An issue is for a person.** It states one outcome a person wants, or one problem a person should know, so that a reader with no context understands it. Its title says the end state in one sentence; its body says what was found, what is wanted and when it is done. It holds no job lists, session names, measures, logs or rules. An issue with two outcomes that can land apart is two issues. It ends with one closing comment. The work, its steps and its reports are in rule.codes' database, in the issue's wave.

A rule that ought to be checked and is not becomes a `lint-candidate` issue, never prose here. A finding is never silenced in code: the rule changes for every repository.

## Where code goes

The test for any code: what is this, stripped of the name its current home gave it? The answer picks the class and the repository, and everything that depends on it is rewritten to use it.

- **Class.** An external document defines the surface: `standard`. A publisher's API is one `composition` in rule-interfaces, named as a publication is (`stripe`, `google-youtube`), with no standards package beneath it and no package beside it for its interface: its contracts choose what a client may ask (Issues#158). For every other library, census computes the class from its dependencies and nobody states it: a library that takes only atoms is an `atom`, every other is a `composition`. `standard-library-extensions` takes no package, and an atom may take it. An extension of Foundation, SwiftUI or the standard library that needs no package goes in that framework's `…-extensions`. A thing the factory sells as a service is a `product` (`delivery`), in rule-works. It holds only what that product decides: its contracts, its prices, its pages and its store. Everything general lives below it, in the package that owns the concept. A product is linked only by its own leaves, its instances and a host repository. Another product takes only its contract and API targets, as a client; a host mounts its Store and Site. A package that calls a vendor keeps what is general in rule-codes, behind an interface it owns; what calls the vendor lives outside rule-codes. A library from outside is given again as a fork in rule-forks; nothing in the fleet depends on a fork.
- **A package is finished to its own laws.** It is designed around its concept, never around one consumer.
- **A general idea lives as low as its own dependencies allow, now.** It moves down in the same piece of work, without waiting for a second consumer. When an edge would point up, the capability moves down.
- **A gap is fixed where it is.** A helper above that makes up for something missing below is a defect below: fix it there, delete the helper.
- **Downstream adjusts, always.** A lower package is never bent, delayed or kept compatible for a consumer.
- **A package or a target** (I1) is never decided by size. A nested `X.Y` that `X`'s own model names stays in the primary target. A *kind* (an `X.Y` nothing in the primary target names) lives in `x` when `x` can take its dependencies without a cycle and without becoming deeper than its concept needs; only otherwise is it `x-y`. A publication is never a kind of its publisher (*Names*). A *role* (a capability over `X`'s types, or `X` made for one backend) is a target of `x` behind a trait. Glue to a platform (I2) or to a peer (I9) is a target, never a package.
- **Never a cycle.** No two packages depend on each other, through a trait or through tests either. Where each of two types gains from the other, one package holds the glue; if neither can, the shared part moves down into a third.
- **A dependency that only a trait's code uses carries that trait's condition** (`condition: .when(traits:)`), in source and test targets, so a user that leaves the trait off does not resolve it. Every other dependency is unconditional unless it is heavy: a database driver, NIO, an HTTP server, a C codec, a platform adapter (I7).

## Names

- **A top-level name is a claim.** `X` says it is the universal X and owns the package `x`. A type that is less nests under its domain.
- **`X.Y`** only when `X` is strictly the larger domain and `Y` has its own representation, invariants or operations. A peer that merely produces or uses `X` owns its own root.
- **`X<Y>`** when one representation works across an open family of `Y`s. **`X<Context>.Z`** only when every nested type depends on `Context`.
- **Standalone `Y` beside `X.Y`** only when they differ in meaning (`Order`, `Bit.Order`).
- **A capability** inverts ownership at the end of the chain (`Map.Coder`, `X.View`); a type has at most one coder.
- **A publication** (a document or an API) is one package, 1:1, under its publisher: the body that issues it (on a document's title page; for an API, the body that gives out its keys and terms), never that body's owner or a brand. A publisher whose name alone names what it issues is that package (`yaml`, `stripe`). Such a package holds each document of its publisher as a target, with no standard package beneath it: PostgreSQL's frontend/backend protocol is a target of `postgresql`. Every other publisher is a bare namespace `p` that holds only its name, and each publication is `p-y` as `P.Y` (`ietf-rfc-3986`, `google-youtube`, `meta-threads`). Higher domains use a publication and wrap no duplicate. A publisher that issues both a document and an API is a bare namespace in rule-codes; its API is its own publication in rule-interfaces.
- **A standard's name** is its publisher's designation read as a path: a dot means "contains". Each number is a level and a repository of its own, a title of several words is one name (`W3C.ReferrerPolicy`), and a level holds a document, members or both.
  - *Part or edition.* A number whose next value puts the old text out of force, while the rest of the designation stays, is an edition; if both can be in force, it is a part. A part nests (`iso-9613-1`, ``ISO.`9613`.`1` ``). An edition is never in the package's name (`nist-fips-180`, ``NIST.FIPS.`180` ``), so the one package of a document holds all its editions. An amendment or correction belongs to the edition it changes.
  - *Plain and dated.* The plain name is the latest edition the package implements, and the README says which. What the next edition removed or changed stays under the older edition's dated name, `number-edition`, beside the plain name and in a target of the same repository (``NIST.FIPS.`180-4` `` in `NIST FIPS 180-4`). Data that states its own edition is read by one type, with the edition as a value.
  - *Inside a document* come the publisher's terms, never chapter numbers. A text with a second label or a second publisher has one home; the other holds aliases or nothing.
- **A semantic type** (I8) exists only when it states an invariant or meaning its parts do not. It is never flattened into raw values for speed: the type is made faster, or the slowness is filed in toolchain-issues.

## Evidence and status

A job lands when its repository's own CI on `main` is green at the pushed commit, and the work that follows it starts at once; a repository without CI lands on the check its session reports at the push. The sweep's record on the branch `sweeps` of rule-codes/.github finds what breaks across repositories, and each red repository becomes a repair job, which goes first. A job that changes a package's public API also updates the packages that use it, in the same job. Where the users do not fit in one job, the jobs that update them are placed and ready to start before the change is pushed, and they push back to back with it: `main` never holds a change without its users. A local green is iteration evidence.

rule-legal is on hold: no session works there until Coen lifts it (18 December 2026).

Public alpha: APIs may change until first tags. All packages get their first tag in one release, after Coen has confirmed the list; no command makes tags yet. On `main`, a package names every rule-codes dependency by `branch: "main"`. A version tag is main's commit plus one commit in which the manifests name versions; the next version is tagged from `main` again, never from an earlier tag. Licence: AGPL 3.0 only, a fork's own code included; a commercial licence is sold at https://rule.codes. The code of a product that is sold is open under the same licence, and its hosted service is sold. What rule.codes runs only for itself may stay private. Independent, not affiliated with Apple or the Swift project. Maintained by [Coen ten Thije Boonkkamp](https://github.com/coenttb); a contribution from outside is merged only after its author has signed the contributor agreement, which is not published yet. Toolchain bugs: [toolchain-issues](https://github.com/rule-codes/toolchain-issues). Security: the [security policy](https://github.com/rule-codes/.github/blob/main/SECURITY.md).
