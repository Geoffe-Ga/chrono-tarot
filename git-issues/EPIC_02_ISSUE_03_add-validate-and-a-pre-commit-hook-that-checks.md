# feat(deck-tool): add `validate` and a pre-commit hook that checks every deck.json

## Role

You are a senior Python engineer writing a small, fully typed command-line tool (mypy strict, ruff) under `scripts/`, test-first with pytest.

## Goal

`scripts/deck validate <pack>` checks a pack against `schemas/deck.schema.json` and the §8.5 rules, exits non-zero with one line per violation, and a pre-commit hook runs it on every committed `deck.json`.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #19 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.4 (TOOL-1, TOOL-3); §8.5
- **Files involved:**
  - `scripts/deck/`: the tool package: `cli.py`, `validate.py`, typed models
  - `scripts/deck/tests/`: pytest over the same fixture packs the Swift tests use
  - `.pre-commit-config.yaml`: a local hook for `deck.json` files
  - `requirements-dev.txt`: `jsonschema`, pinned
- **Prior decisions:** TOOL-3: the schema is the contract; the Swift decoder and the Python tool must agree on the same fixtures.
- **State of the world:** The schema and fixtures exist from #18 and #19.

## Output Format

One pull request containing:

- [ ] The `validate` command, mypy-strict and ruff-clean
- [ ] Tests that every invalid Swift fixture also fails here, with the same rule named
- [ ] The pre-commit hook, and a line in `docs/linting.md`
- [ ] No drive-by changes unrelated to the goal

## Examples

```text
$ scripts/deck validate Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures/decks/invalid-missing-card
invalid-missing-card: cards: expected 78 positions, found 77 (missing pentacles.14)
exit 1
```

## Constraints

**Scope fence:** No image processing: that is `build` in #21.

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #20`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
