# feat(draw): make the draw control a Liquid Glass orb that morphs into the card

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

The draw control is an interactive glass orb tinted by the deck over a slow mesh gradient, pressing it morphs the orb into the card outline, and custom glass falls back to opaque token colours under Reduce Transparency or Increase Contrast.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #27 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.2 DS-1 to DS-7; §6.3 orb, morph, gradient rows; §6.4 UX-2; NFR-3
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DesignSystem/Glass/`: orb component, `GlassEffectContainer`, fallback rules
  - `Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift`: uses the orb and `glassEffectID` for the morph
- **Prior decisions:** DS-4: no glass on glass. DS-1: never glass on card art or body text. All glass APIs used are available from watchOS 26.0 (Appendix B).
- **State of the world:** The reveal exists from #27.

## Output Format

One pull request containing:

- [ ] Orb, morph, and gradient, each with a SwiftUI preview
- [ ] Unit tests for the fallback decision (accessibility settings in, style out)
- [ ] A note in the PR with frame-rate observations on the slowest simulator
- [ ] No drive-by changes unrelated to the goal

## Examples

With Reduce Transparency on, the orb renders as a solid accent-token circle and the morph becomes a cross-fade.

## Constraints

**Scope fence:** Deck-driven retinting of the whole UI is #44; use the active deck's accent token only.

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #28`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
