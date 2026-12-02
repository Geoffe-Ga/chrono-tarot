# feat(reference): list groups and cards and show card detail from the deck library

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Reference lists the active deck's five groups with their own names and counts, a group lists its cards in the deck's order with thumbnail and name, and card detail shows art, name, numeral, group, both meanings, and keywords, without ever writing to the journal.

## Context

- **Parent epic:** #8
- **Predecessor issue(s):** #22 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.2 FR-REF-1, FR-REF-2, FR-REF-3, FR-REF-7; ARCH-11, ARCH-12; NFR-3
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/ReferenceFeature/`: `@Observable ReferenceModel` with a navigation path; group, list, and detail views
  - `Packages/ChronoTarotKit/Sources/AppShell/`: wire `ReferenceModel` with `DeckLibrary`
- **Prior decisions:** Roman numerals for Major Arcana come from the resolved deck, which may override them (§8.1). Lists never decode a full-size image (NFR-3).
- **State of the world:** The Reference area is a placeholder from #13; `DeckLibrary` exists (#22).

## Output Format

One pull request containing:

- [ ] `ReferenceModel` with ≥ 95% coverage, including that it never touches a `JournalStore`
- [ ] Views with previews over the fixture deck
- [ ] An XCUITest: open Reference, pick a group, open a card
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Groups use the deck's own names and counts")
@MainActor
func groups() async throws {
    let model = try await ReferenceModel.fixture()
    #expect(model.groups.map(\.count) == [22, 14, 14, 14, 14])
}
```

## Constraints

**Scope fence:** No flip, search, recents, or Crown stepping: #33 to #36. Locked decks are #45.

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
- [ ] Conventional Commit messages; the PR body has `Refs #8` and `Closes #32`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
