# feat(reference): step cards with the Digital Crown, finish detail effects, and prove S1

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

In a group the Digital Crown steps card to card with a detent haptic, detail uses background extension, scroll-edge effects, and glass keyword chips, and a UI test proves the worst-case card's meaning is reached within three interactions (S1).

## Context

- **Parent epic:** #8
- **Predecessor issue(s):** #33, #34, #35 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.3 card detail, keywords, frames, zoom rows; §6.4 UX-4; §3.3 S1
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/ReferenceFeature/`: Crown stepping, detail effects
  - `Packages/ChronoTarotKit/Sources/DesignSystem/`: keyword chip component in a `GlassEffectContainer(spacing:)`
  - `App/ChronoTarotUITests/`: the S1 interaction-count test
- **Prior decisions:** DS-1: glass on chips, never on art or body text.
- **State of the world:** Flip, search, and recents exist (#33 to #35).

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Whether the zoom navigation transition (`matchedTransitionSource` with `navigationTransition`) is available on watchOS (§6.3).

## Output Format

One pull request containing:

- [ ] Crown stepping with a detent haptic token
- [ ] The S1 test naming the worst-case card and its count
- [ ] The zoom transition if available, else a note in the spec
- [ ] No drive-by changes unrelated to the goal

## Examples

From Reference, the King of Pentacles' meaning is visible after: tap Pentacles, Crown to King, tap. Three interactions.

## Constraints

**Scope fence:** No locked-deck behaviour (#45).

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
- [ ] Conventional Commit messages; the PR body has `Refs #8` and `Closes #36`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
