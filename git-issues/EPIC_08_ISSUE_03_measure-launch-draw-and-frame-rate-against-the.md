# perf: measure launch, draw, and frame rate against the budgets on the slowest watch

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Launch reaches an interactive Draw area within one second, choosing a card takes under 10 ms, and animations hold the frame rate on the slowest supported watch, measured and recorded, with any regression fixed.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #58 (must be merged first)
- **SPEC section:** `docs/SPEC.md` NFR-1, NFR-2, NFR-3; §14 (Liquid Glass cost risk)
- **Files involved:**
  - `docs/performance.md`: method, device, numbers
  - `Packages/ChronoTarotKit/`: fixes as found
- **Prior decisions:** DS-3: keep the number of glass containers on screen small.
- **State of the world:** All features exist.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Which watch models run watchOS 26 and 27, to name the slowest (NFR-1).

## Output Format

One pull request containing:

- [ ] Measured numbers on a real device
- [ ] Fixes for anything over budget
- [ ] No drive-by changes unrelated to the goal

## Examples

On the slowest supported model: cold launch to an interactive Draw area 0.8 s; the reveal holds a steady frame rate.

## Constraints

**Scope fence:** No feature changes.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #59`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
