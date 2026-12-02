# feat(widgets): show the card of the day in complications and the Smart Stack

## Role

You are a senior watchOS engineer experienced with App Intents, App Shortcuts, WidgetKit accessory families, Smart Stack relevance, and App Group containers.

## Goal

Complications in the circular, corner, inline, and rectangular families and a Smart Stack widget show the card of the day or an invitation to draw it, the rectangular family shows the moon-phase stamp, and tapping opens that card.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #54 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.6 FR-SYS-4; FR-DAY-3; ADR-0002
- **Files involved:**
  - `App/ChronoTarot Widgets/`: four family layouts, timeline at local midnight, deep link
- **Prior decisions:** Timeline entries change at the next local midnight via the injected calendar.
- **State of the world:** Card of the day exists (#54); the extension exists (#50).

## Output Format

One pull request containing:

- [ ] Timeline-provider tests for before and after drawing
- [ ] Previews for each family
- [ ] Deep-link handling in `AppShell`, tested
- [ ] No drive-by changes unrelated to the goal

## Examples

Before the daily draw, the inline complication reads "Draw today's card"; after, the rectangular one shows "The Moon · Waxing Gibbous".

## Constraints

**Scope fence:** No control widget (#56).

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #55`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
