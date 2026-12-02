# build: turn on the strict compiler settings and enforce per-module coverage

## Role

You are a senior iOS/watchOS build and CI engineer who knows Xcode 27 build settings, `xcodebuild`, simulator runtimes, and GitHub Actions hardened to pass zizmor in pedantic mode.

## Goal

Every target compiles in Swift 6 language mode with warnings as errors and the stricter upcoming features on, each setting proven active by a violating line that fails the build, and CI fails when a module drops below its §12.3 coverage threshold.

## Context

- **Parent epic:** #5
- **Predecessor issue(s):** #14 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §12.2 (QE-1 to QE-5), §12.3 coverage table, QE-9
- **Files involved:**
  - `App/Config/*.xcconfig`: shared settings; the project file holds none (QE-4)
  - `Packages/ChronoTarotKit/Package.swift`: `swiftSettings` for every target
  - `scripts/coverage-gate.py`: new: reads the coverage report and fails below 100% for `TarotCore`, 95% for services and feature models
  - `.github/workflows/ci.yml`: `swiftlint analyze` and the coverage gate in the macOS job
- **Prior decisions:** QE-3 names explicit `any`, internal imports by default, and member import visibility; confirm the exact setting names against Xcode 27.
- **State of the world:** Targets exist from #13 with default settings. CI runs tests from #14.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Confirm the upcoming-feature setting names against Xcode 27 (QE-3).

## Output Format

One pull request containing:

- [ ] The settings in `.xcconfig` and `Package.swift`
- [ ] A PR description showing, for each setting, the violating line and the build error it produced (then removed)
- [ ] `scripts/coverage-gate.py`, typed and tested with pytest fixtures for pass and fail
- [ ] `swiftlint analyze` running in the macOS job (QE-5)
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
// Temporarily added to prove ExistentialAny is on; must fail the build:
let generator: RandomNumberGenerator = SystemRandomNumberGenerator()
// error: use of protocol 'RandomNumberGenerator' as a type must be written 'any RandomNumberGenerator'
```

## Constraints

**Scope fence:** Do not lower any threshold in §12.3 to get green (QE-9). Do not change module code beyond what the stricter settings force.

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
- [ ] Conventional Commit messages; the PR body has `Refs #5` and `Closes #15`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
