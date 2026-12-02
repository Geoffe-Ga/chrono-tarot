# ci: add Linux domain tests and macOS build-and-test on watchOS 26 and 27

## Role

You are a senior iOS/watchOS build and CI engineer who knows Xcode 27 build settings, `xcodebuild`, simulator runtimes, and GitHub Actions hardened to pass zizmor in pedantic mode.

## Goal

Every pull request runs `swift test` for `TarotCore` on Linux and `xcodebuild test` for the watch app scheme on a watchOS 27 and a watchOS 26 simulator, and `scripts/check-all.sh` runs the same build and tests locally on macOS.

## Context

- **Parent epic:** #5
- **Predecessor issue(s):** #13 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §12.1, §12.4, QE-11, QE-12; ADR-0001
- **Files involved:**
  - `.github/workflows/ci.yml`: new `domain-tests` and `build-and-test` jobs beside `static`
  - `scripts/check-all.sh`: extended with package and watch tests on macOS; static-only on Linux
  - `scripts/test-watch.sh`: new: one entry point for both simulator runtimes, used by CI and locally
- **Prior decisions:** ADR-0001: tests run on both runtimes. GitHub's `xcode-27` image ships watchOS 27 simulators only, so this issue settles how the watchOS 26 runtime reaches the runner.
- **State of the world:** `ci.yml` has one `static` job. `check-all.sh` runs static checks only.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Confirm the runner label and simulator names against actions/runner-images (QE-12) and record what was found in the PR.

## Output Format

One pull request containing:

- [ ] Two new CI jobs, pinned by SHA, with `permissions: {}` defaults, passing actionlint and zizmor (pedantic)
- [ ] A documented, scripted way to install the watchOS 26 simulator runtime on the runner
- [ ] `check-all.sh` that fails if the watch tests fail on either runtime
- [ ] `docs/linting.md` or README updated with the new gate steps
- [ ] No drive-by changes unrelated to the goal

## Examples

A pull request whose only change makes the root-model test from #13 fail shows `Domain tests` passing and `Build and test (watchOS 26)` and `(watchOS 27)` failing, with no retry and no `continue-on-error`.

## Constraints

**Scope fence:** Do not add coverage thresholds yet beyond reporting them; per-module thresholds land with #15. Do not add the archive guard; that is #17.

No job retries, sleeps, or continues on error (QE-11). A step that fails intermittently is fixed, not retried.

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
- [ ] Conventional Commit messages; the PR body has `Refs #5` and `Closes #14`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
