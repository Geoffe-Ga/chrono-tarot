# feat(draw): handle a failed save and a deck that fails to load

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

If saving a draw fails the card is still revealed and the wearer is told it was not saved, and a deck that fails to load shows an explanatory screen with a retry, never a crash and never a fallback card.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #26, #37 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.1 FR-DRAW-4, FR-DRAW-8; ARCH-9; §2.3 (`try?` and `fatalError` defects)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DrawService/`: typed `DrawServiceError` with save and load cases
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: error states and views
- **Prior decisions:** The result is saved before the reveal finishes (FR-DRAW-4). Lint rules `no_silent_try` and `no_fatal_error` apply.
- **State of the world:** Saving goes to `JournalStore` (SwiftData since #37); deck loading to `DeckLibrary` (#22).

## Output Format

One pull request containing:

- [ ] Tests with a failing fake store and a failing fake deck source
- [ ] Copy for both messages in the String Catalog
- [ ] Retry that reloads the deck and recovers without relaunch
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("A failed save still reveals the card and reports it")
@MainActor
func saveFails() async throws {
    let model = DrawModel.fixture(journal: FailingJournalStore())
    await model.draw()
    #expect(model.revealed != nil)
    #expect(model.notice == .notSaved)
}
```

## Constraints

**Scope fence:** Journal-side failure reporting is #42.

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #31`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
