# ci: add the archive guard for the container, the embedded watch app, and the size budget

## Role

You are a senior iOS/watchOS build and CI engineer who knows Xcode 27 build settings, `xcodebuild`, simulator runtimes, and GitHub Actions hardened to pass zizmor in pedantic mode.

## Goal

A CI job archives the container scheme unsigned and fails if the iOS container or the embedded watch app is missing or the installed app exceeds 60 MB, and an exported archive proves the container is still required under Xcode 27.

## Context

- **Parent epic:** #5
- **Predecessor issue(s):** #16 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §12.4 Archive guard; §13.5 (REL-9, REL-10); NFR-4; S7
- **Files involved:**
  - `.github/workflows/ci.yml`: new `archive-guard` job on `xcode-27`
  - `scripts/archive-guard.sh`: new: archive, inspect the product layout, measure size, fail with a clear message
- **Prior decisions:** Wrist Arcana learned that App Store Connect accepts a watch-only app only inside an empty iOS container; removing it broke uploads with a misleading error (§13.5).
- **State of the world:** The project and tracer draw exist from #13 to #16.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Whether 75 MB is measured compressed or installed (Appendix B), and that the container is still required under Xcode 27 (REL-9).

## Output Format

One pull request containing:

- [ ] `scripts/archive-guard.sh`, shellcheck- and shfmt-clean
- [ ] The CI job, passing actionlint and zizmor (pedantic)
- [ ] A PR note recording the export result under Xcode 27 and whether 75 MB is measured compressed or installed
- [ ] No drive-by changes unrelated to the goal

## Examples

Deleting the watch app from the container's embed phase on a branch makes `Archive guard` fail with `archive-guard: watch app not embedded in ChronoTarot.app/Watch/`.

## Constraints

**Scope fence:** No signing, no App Store Connect upload. Do not change targets except to fix what the guard finds.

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
- [ ] Conventional Commit messages; the PR body has `Refs #5` and `Closes #17`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
