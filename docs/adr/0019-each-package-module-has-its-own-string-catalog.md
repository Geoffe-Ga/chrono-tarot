# ADR-0019: Each package module has its own String Catalog

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-04 |
| **Decided by** | The owner, on #31 (a String Catalog per module); the implementer of #31 (keys, the copy type, and the tests that keep the catalog in step) |

## Context

NFR-7 requires every user-facing string to be in a String Catalog. Until #31 there was none: the views in ChronoTarotKit used string literals, which SwiftUI looks up in the app's main bundle. #60 planned a single catalog in the app target, `App/ChronoTarot Watch App/Localizable.xcstrings`.

A catalog in the app target does not see the package's strings. Xcode extracts strings only from the target that owns the catalog, so the package's keys would have to be typed into it by hand, and nothing would fail when a view's key and the catalog drifted apart. The words would also live far from the code that shows them, in a target this repository keeps nearly empty (docs/SPEC.md 9.1).

The owner ruled on #31 on 2026-12-04: a per-module String Catalog. Each package module gets its own `Localizable.xcstrings`, with `defaultLocalization: "en"`. #31 creates DrawFeature's, and #60 adds translations later.

## Decision

- `Package.swift` declares `defaultLocalization: "en"`. A module with words on screen lists its catalog in `sourceResources` as `.process("Localizable.xcstrings")`. Xcode compiles it into the module's resource bundle, so the app and the watch test legs look words up in the compiled catalog. The SwiftPM command line (`swift test` on the host) does not compile a String Catalog: it copies the `.xcstrings` into the bundle as written.
- The module reads its words from `Bundle.module`, never from the main bundle. DrawFeature does this through one type, `DrawCopy`: an enum whose raw values are the catalog's keys, with `text` (a `Text` looked up in the module's bundle) and `string` (for VoiceOver announcements).
- Keys are semantic, such as `draw.deckFailed.title`, not the English sentence. The English is the catalog's value, so a change of wording, which the owner reviews, never changes a key, and a missing key shows up as a key rather than as plausible English.
- Each entry is `"extractionState" : "manual"` and carries a comment for translators. Xcode does not extract keys from `DrawCopy`'s raw values, so the tests keep the catalog in step instead. These checks read the catalog's source JSON, so they run everywhere, host included:
  - the catalog's keys are exactly `DrawCopy`'s cases, in both directions;
  - every key has a comment for translators;
  - the English of each line is pinned, so a wording change is a reviewed change.
- One further check reads the module's bundle. On Xcode builds, which means the watch legs, each case of `DrawCopy` must resolve at run time to its English from the compiled catalog. On the SwiftPM host the catalog is not compiled, so there the check only confirms the bundle holds the `.xcstrings` byte for byte. The compiled lookup is therefore proved on the watch legs alone.
- The app target gets no catalog of its own for package strings. If the app target ever shows words of its own, it gets its own catalog for those only.

## Options considered

- **A catalog per module (chosen).** Words live beside their code. The source checks catch drift in both directions on the host, with no simulator; the compiled lookup is checked on the watch legs. Each later feature module adds its own catalog and a copy type in the same shape. Translations (#60) are added per module.
- **One catalog in the app target, as #60 planned.** One file to translate, but its keys for package views are entered by hand and nothing ties them to the code. A package test cannot read the app's bundle, so drift would show only on a device.
- **Keep literals until #60.** Breaks NFR-7 for every screen built meanwhile, and #60 would have to move every string anyway.

## Consequences

- #60 adds translations to each module's catalog, not to one app catalog, and updates its issue to match.
- Every feature module that adds words on screen adds its catalog to `sourceResources` and a copy type with the same three tests. JournalFeature's and AppShell's few literals still resolve from the main bundle; they move to their modules' catalogs when those modules next change their words, or in #60.
- The strict build (`scripts/strict-build.sh`) compiles the catalog, so a catalog warning fails the gate (QE-2).
