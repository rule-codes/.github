# What you may rely on below 1.0.0

This page is for a user of a package in rule-codes from outside. APIs may change until first tags.

## Take one middle number at a time

Below 1.0.0, a new middle number (`0.1.0` to `0.2.0`) marks a break, and a new last number (`0.1.0` to `0.1.1`) does not. So name a package with `.upToNextMinor`:

```swift
.package(url: "https://github.com/rule-codes/<package>", .upToNextMinor(from: "0.1.0"))
```

SwiftPM's `from: "0.1.0"` would take every release below 1.0.0, the breaking ones included.

The next number is computed by `rule codes release next`, not chosen. A break is what that command counts as one, as listed here.

## What counts as public interface

- Every `public` or `open` declaration that the package's own targets write, a target that no product gives included, with every trait on.
- The conformances of those declarations, and whether a conformer has to write a protocol's requirement.
- The minimum platforms and the tools version in the manifest.
- The package's traits, and which of them are on by default.

Not part of it: anything below `public`, a name that begins with an underscore and what is declared inside a type so named, and `@_spi` declarations. These may change in any release.

## What gives a new middle number

- A public declaration is removed or renamed.
- The text of a declaration changes: a signature, a constraint, an inherited protocol, a parameter's default value. This counts also where your code would still compile. Adding or removing `@frozen` alone does not count.
- A case is added to or removed from a public enum. This holds for every enum, one that says more cases may come included.
- A public protocol gets a requirement that a conformer has to write, or a requirement loses its default.
- A conformance is removed, or the conditions under which it holds change.
- The tools version is raised, or a minimum platform is raised or newly stated.
- A trait is removed, or is no longer on by default.
- A package beneath breaks, and this package re-exports it, shows one of its types in its own public interface, or conforms to one of its protocols.

## What to expect with only a new last number

- A new type, member, function or overload. It can make a call of yours ambiguous, or clash with a name you added yourself.
- A new conformance. It can clash with one you wrote yourself.
- A new protocol requirement that has a default.
- A new trait, a trait newly on by default, a new dependency.
- A change of behaviour that leaves the declarations as they are, the wording of error and log messages included.
- A new deprecation.
- A break in a package beneath that does not show in this package's public interface. The manifest must name the new version, so the number still moves.

## What the command does not see

A break of these kinds can come with a new last number:

- A change of behaviour.
- A product that is removed or renamed while its target stays.
- A declaration that Linux does not compile: the interface is read on Linux.
- A declaration behind a trait, in a package that does not build with every trait on: it is then read with its default traits.
