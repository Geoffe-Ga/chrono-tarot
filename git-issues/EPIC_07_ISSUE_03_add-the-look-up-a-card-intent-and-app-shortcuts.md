# feat(intents): add the Look up a card intent and App Shortcuts phrases

## Role

You are a senior watchOS engineer experienced with App Intents, App Shortcuts, WidgetKit accessory families, Smart Stack relevance, and App Group containers.

## Goal

A "Look up a card" App Intent takes a text-only card entity and answers with its meaning, and App Shortcuts expose both intents to Siri and Shortcuts with spoken phrases.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #51, #34 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.6 FR-SYS-2, FR-SYS-3
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/AppShell/Intents/`: `CardEntity`, `LookUpCardIntent`, `ChronoTarotShortcuts`
- **Prior decisions:** Entities carry text only, never image data; watchOS 27 limits an app's entities to 10 MB in total.
- **State of the world:** The Draw intent is real (#51); `CardSearch` exists (#34).

## Output Format

One pull request containing:

- [ ] Entity query tests using `CardSearch`
- [ ] A test bounding the total entity payload
- [ ] Phrases in the String Catalog
- [ ] No drive-by changes unrelated to the goal

## Examples

"What does the Three of Swords mean in ChronoTarot?" answers with the active deck's upright meaning.

## Constraints

**Scope fence:** No controls (#56).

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #52`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
