# feat(journal): show entry detail from its snapshot, with a placeholder when art is gone

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Entry detail shows art, name, orientation, date and time, deck, the meaning as it was when drawn, and the note, and stays readable with a deck-coloured placeholder when the deck or its art is no longer available.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #38 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.3 FR-JRN-3, FR-JRN-10; IAP-4
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: detail view and destination state
- **Prior decisions:** Snapshots, not live lookups, carry name and meaning (FR-JRN-10), so a refunded deck's entries stay readable.
- **State of the world:** The grouped list exists (#38).

## Output Format

One pull request containing:

- [ ] Model tests with a missing deck and with missing art
- [ ] Locale-formatted date and time (NFR-7)
- [ ] No drive-by changes unrelated to the goal

## Examples

An entry from a deck that was refunded shows its saved title and meaning over a placeholder in that deck's colours.

## Constraints

**Scope fence:** Note editing is #40.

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #39`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
