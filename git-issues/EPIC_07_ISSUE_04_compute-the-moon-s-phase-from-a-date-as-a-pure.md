# feat(core): compute the moon's phase from a date as a pure function

## Role

You are a senior Swift engineer writing pure, Foundation-only domain code in the `TarotCore` module of `Packages/ChronoTarotKit`, test-first with Swift Testing.

## Goal

`TarotCore` names one of the eight moon phases for any date, agreeing with a published almanac to within a day, verified by a table of known dates that runs on Linux.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #17 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.5 FR-DAY-5; ADR-0002
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/MoonPhase.swift`: pure function; no clock
  - `Packages/ChronoTarotKit/Tests/TarotCoreTests/MoonPhaseTests.swift`: table-driven
- **Prior decisions:** The phase is derived from the entry's date, not stored (ADR-0002).
- **State of the world:** Nothing yet.

## Output Format

One pull request containing:

- [ ] The function with 100% coverage
- [ ] A table of at least 24 almanac dates spanning several years, with its source cited
- [ ] A name and an SF Symbol for each phase
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Known full moons are named full within a day", arguments: KnownPhases.fullMoons)
func fullMoons(date: Date) {
    #expect(MoonPhase.isWithinOneDay(of: .full, around: date, calendar: .utc))
}
```

## Constraints

**Scope fence:** No UI; the stamp is shown in #54 and #55.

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #53`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
