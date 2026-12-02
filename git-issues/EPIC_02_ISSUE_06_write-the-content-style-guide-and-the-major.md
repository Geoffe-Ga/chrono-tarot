# docs(content): write the content style guide and the Major Arcana base text for owner approval

## Role

You are a careful tarot-content writer and editor who drafts card text to a style guide, cites the traditional sources you lean on, and hands every card to the owner for approval.

## Goal

A style guide for card text exists, and the 22 Major Arcana entries of the base text are drafted to it, cite their sources, validate, and are approved card by card by the owner in the pull request.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #19 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §6.6 Voice; §8.2 Card content; ADR-0004
- **Files involved:**
  - `docs/content-style-guide.md`: voice, length limits for a watch screen, keyword rules, the no-prediction rule
  - `Decks/base-text.json`: base text for `major.00` to `major.21`
  - `docs/content-sources.md`: sources consulted, per card
- **Prior decisions:** ADR-0004: text is drafted for this project, never copied; the owner edits and approves it; no card ships unapproved. Wrist Arcana's keywords were machine-split from sentences (§2.3).
- **State of the world:** The base-text format and layering exist from #19.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Approval.** The owner approves each card in review (ADR-0004). The PR does not merge until every card is ticked.

## Output Format

One pull request containing:

- [ ] The style guide
- [ ] 22 entries: title, upright and reversed meanings, 3–6 keywords per orientation (≤ 3 words each), one-line summary
- [ ] A per-card approval checklist in the PR body for the owner
- [ ] No drive-by changes unrelated to the goal

## Examples

```json
"major.00": {
  "title": "The Fool",
  "summary": "A beginning taken on trust.",
  "upright": { "meaning": "Traditionally associated with new beginnings …", "keywords": ["beginnings", "trust", "spontaneity"] },
  "reversed": { "meaning": "Traditionally associated with recklessness …", "keywords": ["recklessness", "hesitation", "naivety"] }
}
```

## Constraints

**Scope fence:** Major Arcana only; the minors are #24. No Marseille text (Epic 6). No predictions, health, or financial claims (§6.6).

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #23`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
