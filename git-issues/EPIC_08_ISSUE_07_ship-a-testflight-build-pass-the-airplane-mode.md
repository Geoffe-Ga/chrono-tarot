# build(release): ship a TestFlight build, pass the Airplane Mode check, and submit

## Role

You are a release engineer and App Store specialist preparing a watch-only app for App Review under guideline 4.3(b).

## Goal

A signed build of version 1.0 with the Tarot de Marseille in-app purchase is on TestFlight, passes the recorded Airplane Mode check (S3) on a device, and is submitted for review.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #62, #59, #61, #49 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §3.3 S3, S7, S8; §13.4 REL-7; §13.5
- **Files involved:**
  - `docs/release-checklist.md`: the per-release manual checks, filled in
- **Prior decisions:** REL-7: the first in-app purchase goes to review with the app version.
- **State of the world:** The listing and notes exist (#62).

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Submission.** The owner signs, uploads, and submits; this issue prepares and records.

## Output Format

One pull request containing:

- [ ] The filled-in checklist
- [ ] The archive-guard numbers for the release build
- [ ] The submission record
- [ ] No drive-by changes unrelated to the goal

## Examples

Checklist row: "Airplane Mode: draw, reference, journal edit, owned premium deck opens. Pass (device and watchOS version recorded)."

## Constraints

**Scope fence:** No code changes except fixes the checks force, each in its own PR.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #63`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
