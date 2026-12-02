# feat(intents): draw and save a card from Siri through DrawService with no delay

## Role

You are a senior watchOS engineer experienced with App Intents, App Shortcuts, WidgetKit accessory families, Smart Stack relevance, and App Group containers.

## Goal

The "Draw a card" App Intent draws through `DrawService`, saves to the journal, and answers with the card's name and meaning without opening the app or waiting on any animation.

## Context

- **Parent epic:** #11
- **Predecessor issue(s):** #50 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.6 FR-SYS-1; §2.3 (Siri view-model defect)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/AppShell/Intents/DrawCardIntent.swift`: uses the shared service from the composition root
- **Prior decisions:** Same draw rules as the UI (§11); the reversals setting applies.
- **State of the world:** The stub intent exists (#50).

## Output Format

One pull request containing:

- [ ] Intent tests with a seeded generator and an in-memory store
- [ ] A test that the intent path never waits on the clock
- [ ] No drive-by changes unrelated to the goal

## Examples

"Draw a card in ChronoTarot" answers: "The Star, upright. Traditionally associated with hope and renewal."

## Constraints

**Scope fence:** The lookup intent and shortcuts are #52.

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
- [ ] Conventional Commit messages; the PR body has `Refs #11` and `Closes #51`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
