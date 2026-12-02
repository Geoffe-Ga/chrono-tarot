# feat(system): add the widget extension and a stub Draw intent sharing the App Group

## Role

You are a senior watchOS engineer experienced with App Intents, App Shortcuts, WidgetKit accessory families, Smart Stack relevance, and App Group containers.

## Goal

A widget extension builds and shows a stub rectangular accessory widget reading the App Group journal, and a stub "Draw a card" App Intent returns a fixed dialog, both on watchOS 26 and 27.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #26, #37 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §5 App structure; §7.6; ADR-0002
- **Files involved:**
  - `App/ChronoTarot Widgets/`: the extension target and one widget
  - `Packages/ChronoTarotKit/Sources/AppShell/Intents/`: stub `DrawCardIntent`
- **Prior decisions:** The widget and intents read the journal through the App Group (§5, ADR-0002).
- **State of the world:** The App Group store exists (#37); `DrawService` exists (#26).

## Output Format

One pull request containing:

- [ ] The target, embedded and checked by the archive guard
- [ ] Widget timeline-provider tests with stub data
- [ ] No drive-by changes unrelated to the goal

## Examples

Adding the widget to the Smart Stack shows "Card of the day: tap to draw" from stub data.

## Constraints

**Scope fence:** No real drawing in the intent (#51); no card of the day (#54).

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #50`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
