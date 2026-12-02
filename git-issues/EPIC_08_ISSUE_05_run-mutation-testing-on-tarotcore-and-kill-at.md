# test(core): run mutation testing on TarotCore and kill at least 80% of mutants

## Role

You are a senior Swift engineer writing pure, Foundation-only domain code in the `TarotCore` module of `Packages/ChronoTarotKit`, test-first with Swift Testing.

## Goal

Mutation testing runs on `TarotCore` with a documented, scripted command, kills at least 80% of mutants, and each surviving mutant is killed by a new test or explained.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #53, #34, #40 (must be merged first)
- **SPEC section:** `docs/SPEC.md` QE-10
- **Files involved:**
  - `scripts/mutation-test.sh`: pinned tool, one command
  - `docs/mutation-testing.md`: results and survivors
- **Prior decisions:** QE-10: run before each release; not a merge gate.
- **State of the world:** `TarotCore` is complete.

## Output Format

One pull request containing:

- [ ] The script and a recorded run
- [ ] New tests for killed survivors
- [ ] No drive-by changes unrelated to the goal

## Examples

`scripts/mutation-test.sh` reports 214 of 250 mutants killed (85.6%) and lists the 36 survivors with dispositions.

## Constraints

**Scope fence:** Do not add it to `check-all.sh` or CI as a gate.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #61`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
