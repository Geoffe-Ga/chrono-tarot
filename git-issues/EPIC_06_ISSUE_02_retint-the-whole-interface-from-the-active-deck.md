# feat(design): retint the whole interface from the active deck's theme

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Changing the active deck retints every screen through DesignSystem tokens driven by the deck manifest's accent and gradient, with text contrast at 4.5:1 in normal and Increase Contrast modes.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #43, #28 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.2 DS-6, DS-7; §6.3 Changing decks row; A11Y-3
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DesignSystem/Theme.swift`: theme environment from the manifest
- **Prior decisions:** Contrast is validated on the manifest in #19; this issue applies it.
- **State of the world:** The orb uses the accent token only (#28).

## Output Format

One pull request containing:

- [ ] Theme tests from fixture manifests
- [ ] Previews for both launch decks
- [ ] No drive-by changes unrelated to the goal

## Examples

Switching from Waite–Smith (violet accent) to the test deck retints the orb, chips, toolbar tint, and gradient in one step.

## Constraints

**Scope fence:** No new manifest fields.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #44`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
