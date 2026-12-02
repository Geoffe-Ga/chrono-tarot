# feat(journal): report every failed write and never reset an unopenable store

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Every journal write that fails is reported to the wearer, and if the store cannot be opened the app says so, keeps the file untouched, and still offers Reference and unsaved draws.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #41 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.3 FR-JRN-9; NFR-8, NFR-9; DATA-4; §2.3 (silent `try?`, `fatalError`, deleted database)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/Journal/`: typed `JournalError`; data protection on the store file
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: error states
  - `Packages/ChronoTarotKit/Sources/AppShell/`: degraded mode when the store is unavailable
- **Prior decisions:** NFR-9: the app never deletes or resets the journal by itself. Wrist Arcana deleted it on a failed migration.
- **State of the world:** All journal features exist (#37 to #41).

## Output Format

One pull request containing:

- [ ] Tests with a failing store for every write
- [ ] A test that an unopenable store file is byte-for-byte unchanged afterwards
- [ ] A migration test template documented for v2
- [ ] No drive-by changes unrelated to the goal

## Examples

Launching with a corrupt store shows "Your journal couldn't be opened. It hasn't been changed." while Draw and Reference keep working.

## Constraints

**Scope fence:** No recovery or repair tooling; keeping the file is the requirement.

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #42`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
