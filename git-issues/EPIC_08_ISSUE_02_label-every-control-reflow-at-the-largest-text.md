# fix(a11y): label every control, reflow at the largest text size, and meet contrast

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Every control and image has a VoiceOver label, a drawn card reads as name, orientation, and deck, all text reflows at the largest Dynamic Type size without truncating meanings, text over art or glass meets 4.5:1, and nothing depends on colour alone.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #57, #55, #47, #42, #36, #31 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.5 A11Y-1 to A11Y-4
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/*Feature/`: labels and layout
  - `Packages/ChronoTarotKit/Sources/DesignSystem/`: dimming layers (DS-5)
- **Prior decisions:** DS-5: clear glass over art always has a dimming layer.
- **State of the world:** All features exist (Epics 3–7).

## Output Format

One pull request containing:

- [ ] Fixes with previews at accessibility sizes
- [ ] The audit from #57 green on every screen
- [ ] No drive-by changes unrelated to the goal

## Examples

At the largest accessibility size, the Ten of Swords' reversed meaning scrolls in full with no ellipsis.

## Constraints

**Scope fence:** No feature changes.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #58`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
