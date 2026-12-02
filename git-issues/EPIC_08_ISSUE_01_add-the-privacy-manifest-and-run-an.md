# build(release): add the privacy manifest and run an accessibility audit in UI tests

## Role

You are a senior iOS/watchOS build and CI engineer who knows Xcode 27 build settings, `xcodebuild`, simulator runtimes, and GitHub Actions hardened to pass zizmor in pedantic mode.

## Goal

The app ships a privacy manifest declaring no tracking, no collected data, and reasons for any required-reason API, and CI runs an accessibility audit over every screen the UI tests reach, failing on any issue.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #17 (must be merged first)
- **SPEC section:** `docs/SPEC.md` NFR-5, NFR-6; §6.5 A11Y-5; REL-4
- **Files involved:**
  - `App/ChronoTarot Watch App/PrivacyInfo.xcprivacy`: and one for each later extension
  - `App/ChronoTarotUITests/`: audit calls
- **Prior decisions:** REL-4: the privacy label is Data Not Collected.
- **State of the world:** UI tests exist from #16 onward.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Whether `performAccessibilityAudit` runs on watchOS (A11Y-5).

## Output Format

One pull request containing:

- [ ] Privacy manifests
- [ ] The audit in UI tests, or a manual checklist in `docs/release-checklist.md` if it is unavailable on watchOS
- [ ] No drive-by changes unrelated to the goal

## Examples

`try app.performAccessibilityAudit()` on the Draw area passes in CI on both runtimes.

## Constraints

**Scope fence:** Fixing findings beyond the screens touched is #58.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #57`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
