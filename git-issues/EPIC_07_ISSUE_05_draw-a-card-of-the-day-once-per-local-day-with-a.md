# feat(draw): draw a card of the day once per local day with a moon-phase stamp

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Once per local day the wearer can draw a card of the day, saved to the journal as the daily card with a moon-phase stamp, stable until the next local day even across time-zone travel, and never drawn without the wearer asking.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #53, #38, #27 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.5 FR-DAY-1 to FR-DAY-4; §8.6 `kind`; ADR-0002
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DrawService/`: `cardOfTheDay(now:calendar:)` using the journal as the record
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: invitation and stamped display
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: stamp on daily entries
- **Prior decisions:** Ordinary draws carry no stamp (FR-DAY-4). Injected `now` and `Calendar` only (ARCH-6).
- **State of the world:** Moon phase exists (#53); the journal stores `kind` (#37).

## Output Format

One pull request containing:

- [ ] Tests with fixed dates crossing midnight and zones
- [ ] A test that nothing is drawn without an explicit request
- [ ] No drive-by changes unrelated to the goal

## Examples

Drawing the daily card in New York at 21:00, then flying to Paris, still shows the same card until the wearer's next local day begins.

## Constraints

**Scope fence:** Complications are #55.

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #54`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
