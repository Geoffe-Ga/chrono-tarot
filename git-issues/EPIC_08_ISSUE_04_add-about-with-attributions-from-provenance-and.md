# feat(about): add About with attributions from provenance and audit the String Catalog

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

About shows the version, each deck's attribution from its provenance record, the privacy statement, the reflection-and-entertainment notice, and that every draw is a fresh shuffle, and every user-facing string is in the String Catalog with locale-aware formatting.

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #47 (must be merged first)
- **SPEC section:** `docs/SPEC.md` FR-SET-1 (About); REL-6; §6.6; NFR-7; ADR-0003
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DecksFeature/AboutView.swift`: About
  - `App/ChronoTarot Watch App/Localizable.xcstrings`: the catalog
- **Prior decisions:** REL-6: attribution comes from each manifest's provenance.
- **State of the world:** Settings exist (#29, #47).

## Output Format

One pull request containing:

- [ ] About with model tests over fixture manifests
- [ ] A build failure for any string outside the catalog (QE-2)
- [ ] No drive-by changes unrelated to the goal

## Examples

About lists "Waite–Smith (1909): illustrated by Pamela Colman Smith for A. E. Waite, London, 1909" followed by the scan source.

## Constraints

**Scope fence:** No new settings.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #60`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
