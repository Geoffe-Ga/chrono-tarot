# docs(content): draft the Minor Arcana base text, one suit per pull request, for owner approval

## Role

You are a careful tarot-content writer and editor who drafts card text to a style guide, cites the traditional sources you lean on, and hands every card to the owner for approval.

## Goal

All 56 Minor Arcana entries of the base text are drafted to the style guide, cite their sources, validate, and are approved by the owner, arriving as four pull requests (Wands, Cups, Swords, Pentacles).

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #23 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.2; ADR-0004
- **Files involved:**
  - `Decks/base-text.json`: entries `wands.01` to `pentacles.14`
  - `docs/content-sources.md`: sources per card
- **Prior decisions:** ADR-0004: text arrives a suit at a time so approval is a matter of record.
- **State of the world:** The style guide and Major Arcana text exist from #23.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Approval.** The owner approves each card (ADR-0004).

## Output Format

One pull request containing:

- [ ] Four PRs, each one suit of 14 cards, each with a per-card approval checklist
- [ ] `scripts/deck validate` passing with all 78 positions present after the last PR
- [ ] No drive-by changes unrelated to the goal

## Examples

A Cups PR adds `cups.01` … `cups.14`; its body lists fourteen unticked boxes the owner ticks while reviewing.

## Constraints

**Scope fence:** Base text only. The Marseille deck's own pip and court text is #49.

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #24`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
