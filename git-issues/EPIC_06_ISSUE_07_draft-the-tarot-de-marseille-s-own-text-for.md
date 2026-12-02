# docs(content): draft the Tarot de Marseille's own text for owner approval

## Role

You are a careful tarot-content writer and editor who drafts card text to a style guide, cites the traditional sources you lean on, and hands every card to the owner for approval.

## Goal

The Marseille manifest overrides the meanings of its pip and court cards with text drafted to the style guide for that tradition, citing sources, and approved card by card by the owner.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #48, #23 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.2 (Marseille overrides); ADR-0004, ADR-0007
- **Files involved:**
  - `Decks/tarot-de-marseille/deck.json`: per-card meaning and keyword overrides
  - `docs/content-sources.md`: Marseille sources
- **Prior decisions:** ADR-0007: pip cards carry no scenes and are read by number and suit.
- **State of the world:** The Marseille pack with titles and structure exists (#48).

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Approval.** The owner approves each card (ADR-0004).

## Output Format

One pull request containing:

- [ ] Overrides for the pip and court cards, in PRs by suit
- [ ] Per-card approval checklists
- [ ] No drive-by changes unrelated to the goal

## Examples

`pentacles.03` (Trois de Deniers) gets a meaning written for the Marseille reading of number and suit, not the Waite–Smith scene.

## Constraints

**Scope fence:** Text only; no art or code changes.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #49`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
