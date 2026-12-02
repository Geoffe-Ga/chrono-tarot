# feat(journal): delete by swipe, by selection, and all at once; explain an empty journal

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

One entry deletes by swipe, several by selection after a confirmation stating the count, and all after a confirmation stating the count and that it cannot be undone, and an empty journal explains how to make the first entry.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #40 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.3 FR-JRN-5 to FR-JRN-8; NFR-7 (plurals)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: selection mode, confirmations, empty state
- **Prior decisions:** Confirmations use String Catalog plurals (NFR-7).
- **State of the world:** List, detail, and notes exist (#38 to #40).

## Output Format

One pull request containing:

- [ ] Model tests for each flow, including cancel
- [ ] An XCUITest for one journal edit (§12.3 App row)
- [ ] No drive-by changes unrelated to the goal

## Examples

Selecting three entries and deleting asks "Delete 3 entries?"; Clear All on 120 entries asks "Delete all 120 entries? This can't be undone."

## Constraints

**Scope fence:** Failure reporting for these writes is #42.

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #41`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
