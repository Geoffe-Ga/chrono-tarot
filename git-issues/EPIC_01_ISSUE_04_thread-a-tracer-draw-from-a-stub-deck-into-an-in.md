# feat(app): thread a tracer draw from a stub deck into an in-memory journal

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Tapping the draw control on the Draw area draws one of three stub cards using the injected random generator, shows its name, and the Journal area lists it, all wired through the composition root, and an XCUITest proves launch → draw → journal.

## Context

- **Parent epic:** #5
- **Predecessor issue(s):** #15 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §9.3 (ARCH-5, ARCH-6), §9.5 (ARCH-11, ARCH-12), §12.3 App row, QE-8, DS-7
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/`: a three-card `StubDeck`
  - `Packages/ChronoTarotKit/Sources/Journal/`: `JournalStore` protocol and an in-memory implementation
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: `@Observable DrawModel` and a placeholder view
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: `@Observable JournalModel` and a plain list
  - `Packages/ChronoTarotKit/Sources/DesignSystem/`: first tokens: colour, type, spacing (DS-7)
  - `Packages/ChronoTarotKit/Sources/AppShell/`: `CompositionRoot` and `Live/` (system RNG, clock, calendar)
  - `App/ChronoTarotUITests/`: one smoke test; launch arguments select a fixed seed and reduced motion
- **Prior decisions:** CLAUDE.md: every draw uses the injected `RandomNumberGenerator`. No singletons and no default arguments that construct dependencies (ARCH-5).
- **State of the world:** Modules are placeholders from #13; CI and strict settings exist from #14 and #15.

## Output Format

One pull request containing:

- [ ] Production code in the modules above, every long-lived object built once in `CompositionRoot`
- [ ] Swift Testing suites for `DrawModel` and `JournalModel` using a seeded generator
- [ ] One XCUITest: launch, tap draw, swipe to Journal, see the card
- [ ] DesignSystem tokens used for every colour, font, and spacing in the new views
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("A draw appends the drawn card to the journal")
@MainActor
func drawAppends() async throws {
    let journal = InMemoryJournalStore()
    let model = DrawModel(deck: .stub, journal: journal, generator: SeededGenerator(seed: 7))
    await model.draw()
    let entries = try await journal.entries()
    #expect(entries.map(\.cardID) == [model.revealed?.cardID])
}
```

## Constraints

**Scope fence:** The draw choice here is a stub; the real engine is #26. No SwiftData (Epic 5) and no reveal animation (Epic 3).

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
- [ ] Conventional Commit messages; the PR body has `Refs #5` and `Closes #16`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
