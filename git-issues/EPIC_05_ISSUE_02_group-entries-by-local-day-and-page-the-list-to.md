# feat(journal): group entries by local day and page the list to 5,000 entries

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

The journal groups entries by the local day of each entry's recorded time zone, loads in pages, and scrolls smoothly with 5,000 entries.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #37 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.3 FR-JRN-1, FR-JRN-2; §8.6 `timeZoneID`; NFR-3; NFR-7
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: day grouping and paging in `JournalModel`
  - `Packages/ChronoTarotKit/Sources/Journal/`: paged fetch with a stable sort
- **Prior decisions:** Grouping uses the zone recorded at draw time, so travel does not move entries between days (§8.6).
- **State of the world:** A flat list exists (#37).

## Output Format

One pull request containing:

- [ ] Grouping tests with fixed calendars and zones
- [ ] Paging tests over 5,000 in-memory entries
- [ ] Thumbnails only in rows (NFR-3)
- [ ] No drive-by changes unrelated to the goal

## Examples

An entry drawn at 23:30 in Tokyo stays under that Tokyo date after the wearer flies to London.

## Constraints

**Scope fence:** No detail, notes, or deletes (#39 to #41).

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #38`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
