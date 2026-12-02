# feat(system): add a Control Center and Action button control to draw, if watchOS offers it

## Role

You are a senior watchOS engineer experienced with App Intents, App Shortcuts, WidgetKit accessory families, Smart Stack relevance, and App Group containers.

## Goal

If controls are available to watchOS apps, a control draws a card through the Draw intent from Control Center and the Action button; if not, the issue closes with the evidence.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #51 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.6 FR-SYS-5
- **Files involved:**
  - `App/ChronoTarot Widgets/`: a control widget, if supported
- **Prior decisions:** The control reuses `DrawCardIntent`; no new draw path.
- **State of the world:** The Draw intent exists (#51).

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Whether controls are available to watchOS apps (§7.6).

## Output Format

One pull request containing:

- [ ] The control and its test, or a spec PR recording that it is unavailable
- [ ] No drive-by changes unrelated to the goal

## Examples

Pressing the Action button with the control assigned draws a card and shows the result.

## Constraints

**Scope fence:** No new intents.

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #56`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
