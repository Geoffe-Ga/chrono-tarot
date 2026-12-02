# feat(draw): reveal the card at full height and open card detail

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

After a draw the card turns over in at most 1.2 seconds, a tap skips the reveal, the card then fills the screen, and tapping it or the info button opens card detail with art, name, orientation, meaning, keywords, and a note action; Done returns to Draw.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #26 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.3 Reveal row; §6.4 UX-1, UX-2; §7.1 FR-DRAW-5, FR-DRAW-6; ARCH-11
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: reveal state machine in `DrawModel`; reveal and detail views
  - `Packages/ChronoTarotKit/Sources/DesignSystem/`: card view, motion durations, corner token (watchOS 26) / `concentricCornerRadii` (27)
- **Prior decisions:** ADR-0001: watchOS 27 APIs sit behind an availability check with a watchOS 26 fallback. Navigation state is a value in the model (ARCH-11).
- **State of the world:** Draws come from `DrawService` (#26) and show only a name.

## Output Format

One pull request containing:

- [ ] Reveal with `rotation3DEffect` driven by the injected clock; cross-fade under Reduce Motion
- [ ] Card detail and navigation as a value in `DrawModel`, unit-tested
- [ ] The note action routed to a placeholder until #40
- [ ] The UI smoke test updated to tap through to detail
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("A tap during the reveal skips to the revealed card")
@MainActor
func skip() async {
    let model = DrawModel.fixture(clock: ImmediateClock())
    await model.draw()
    model.tapCard()
    #expect(model.phase == .revealed)
}
```

## Constraints

**Scope fence:** No glass orb or morph (#28). Haptics and Double Tap are #30.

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #27`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
