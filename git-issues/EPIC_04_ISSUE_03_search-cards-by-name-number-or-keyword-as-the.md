# feat(reference): search cards by name, number, or keyword as the wearer types

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Search on Reference finds cards by name, numeral or number, or keyword from dictation, scribble, or the keyboard, updating results as the wearer types.

## Context

- **Parent epic:** #8
- **Predecessor issue(s):** #32 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.2 FR-REF-5; NFR-7 (locale-aware matching)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/CardSearch.swift`: pure, diacritic- and case-insensitive matching over a resolved deck
  - `Packages/ChronoTarotKit/Sources/ReferenceFeature/`: `.searchable` binding to the model
- **Prior decisions:** Search keys on the position identifier and the deck's own titles, so "La Force" and "XI" find `major.08` in a Marseille deck (§8.1).
- **State of the world:** Groups and detail exist (#32).

## Output Format

One pull request containing:

- [ ] `CardSearch` with 100% coverage, table-driven tests
- [ ] Ranking: exact title, then prefix, then keyword
- [ ] An XCUITest typing a query
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Search matches numerals, titles, and keywords", arguments: [
    ("XVI", "major.16"), ("tower", "major.16"), ("upheaval", "major.16"),
])
func search(query: String, expected: String) {
    #expect(CardSearch(deck: .fixture).results(for: query).first?.position.rawValue == expected)
}
```

## Constraints

**Scope fence:** No recents (#35).

**No suppressions (this repository's rule, stricter than the skill default):**

> No `swiftlint:disable`, `swiftformat:disable`, `# noqa`, `# type: ignore`, `# pylint: disable`, `# shellcheck disable=`, `# zizmor: ignore`, or any other silencer, and no `@unchecked Sendable`, `nonisolated(unsafe)`, `try?`, or `fatalError`. There is no escape hatch: `no_suppression_comments` and the `no-suppressions` hook enforce it. If a rule is wrong for the project, change the config in its own pull request with the reason written down (`docs/linting.md`).

**Non-negotiables (CLAUDE.md):** wrist only, with no code in the iOS container; no network requests; every draw uses the injected `RandomNumberGenerator`; rewrite, don't port, Wrist Arcana; no skipped, retried, or quarantined tests; public-domain art only, with provenance.

**Tracer-code invariant:** the app still launches and draws after this PR merges (§12.6). If your change breaks another area, you have gone outside scope: revert and re-plan.

## Definition of Done (stay-green, §12.6)

- [ ] A failing test came first (Swift Testing for unit tests; XCTest only for XCUITest), and it is deterministic: seeded randomness, an instant clock, a fixed date and calendar, an in-memory store (QE-7)
- [ ] `scripts/check-all.sh` exits 0, with watch tests passing on watchOS 26 **and** 27 once #14 has landed
- [ ] Coverage thresholds hold: `TarotCore` 100%, services and feature models at least 95% (§12.3), none lowered
- [ ] No suppressions added; public declarations documented
- [ ] `docs/SPEC.md` updated if behaviour changed; a new ADR if an architectural choice was made
- [ ] The app still launches and draws
- [ ] Conventional Commit messages; the PR body has `Refs #8` and `Closes #34`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
