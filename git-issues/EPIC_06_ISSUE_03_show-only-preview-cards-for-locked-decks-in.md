# feat(decks): show only preview cards for locked decks, in Decks and Reference

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

A deck the wearer does not own shows its preview cards, description, price, and a buy button, Reference shows only its preview cards, its other art is never displayed, and it cannot be made active.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #43 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.4 FR-DECK-3; §7.2 FR-REF-8; §10.3 IAP-8
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DecksFeature/`: locked-deck detail
  - `Packages/ChronoTarotKit/Sources/ReferenceFeature/`: preview-only filtering
- **Prior decisions:** IAP-8: locked art is in the bundle but never shown beyond previews.
- **State of the world:** Catalog and fake entitlements exist (#43).

## Output Format

One pull request containing:

- [ ] Model tests that a locked deck exposes exactly its `previewCards`
- [ ] A test that activating a locked deck is refused
- [ ] No drive-by changes unrelated to the goal

## Examples

The locked test deck in Reference lists four cards, matching its `previewCards`.

## Constraints

**Scope fence:** The buy button calls the provider protocol; real StoreKit is #46.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #45`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
