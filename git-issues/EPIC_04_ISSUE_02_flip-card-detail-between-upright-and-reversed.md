# feat(reference): flip card detail between upright and reversed

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

A control on card detail flips between upright and reversed: the art rotates, the matching meaning comes first, and the state is shown by orientation and a label, not colour alone.

## Context

- **Parent epic:** #8
- **Predecessor issue(s):** #32 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.2 FR-REF-4; A11Y-4; UX-2
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/ReferenceFeature/`: orientation in the detail state; flip control
- **Prior decisions:** ADR-0003: reversed meanings appear in Reference whatever the reversals setting.
- **State of the world:** Detail exists from #32 and shows both meanings in fixed order.

## Output Format

One pull request containing:

- [ ] Model tests for meaning order per orientation
- [ ] Reduce Motion cross-fade for the rotation
- [ ] VoiceOver label announcing the orientation
- [ ] No drive-by changes unrelated to the goal

## Examples

Flipping The Tower to reversed rotates the art 180°, moves the reversed meaning to the top, and VoiceOver reads "The Tower, reversed".

## Constraints

**Scope fence:** Search and recents are #34 and #35.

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
- [ ] Conventional Commit messages; the PR body has `Refs #8` and `Closes #33`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
