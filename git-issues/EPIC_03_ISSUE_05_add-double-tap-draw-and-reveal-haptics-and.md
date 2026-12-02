# feat(draw): add Double Tap, draw and reveal haptics, and Always On behaviour

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Double Tap draws a card on the Draw area, the draw and reveal each play one DesignSystem haptic, and in Always On animation stops, the gradient freezes, and note text is hidden.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #28, #29 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.4 UX-3, UX-5, UX-6; NFR-8; S2
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DesignSystem/Haptics.swift`: haptic tokens
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: `handGestureShortcut(.primaryAction)`, `sensoryFeedback`, luminance handling
- **Prior decisions:** DS-7: haptics are tokens. The S2 criterion is one tap or one Double Tap from launch.
- **State of the world:** The orb, reveal, and settings exist from #27 to #29.

## Output Format

One pull request containing:

- [ ] Unit tests that the model emits the draw and reveal haptic triggers once each
- [ ] An XCUITest for S2 (one tap from launch to revealed card)
- [ ] `privacySensitive()` on note text
- [ ] No drive-by changes unrelated to the goal

## Examples

In Always On, the Draw area shows the last revealed card with a frozen gradient and no orb animation.

## Constraints

**Scope fence:** No complications or Smart Stack (Epic 7).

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #30`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
