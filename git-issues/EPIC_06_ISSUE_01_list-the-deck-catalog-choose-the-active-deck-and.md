# feat(decks): list the deck catalog, choose the active deck, and stub entitlements

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Decks and Settings lists installed decks first, then decks to buy, selecting an owned deck makes it active everywhere and persists, ownership comes from an `EntitlementProvider` (a fake for now), and a premium test deck exercises the path outside release builds.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #25, #29, #32 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.4 FR-DECK-1, FR-DECK-2; §10.2 IAP-2; §10.4 IAP-11; IAP-7; ARCH-2
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DecksFeature/`: catalog model and views
  - `Packages/ChronoTarotKit/Sources/DeckStore/`: `EntitlementProvider` protocol and `FakeEntitlementProvider`
  - `Decks/premium-test/`: test-only premium deck excluded from release builds
- **Prior decisions:** ADR-0006: a purchase unlocks a bundled deck. IAP-7: nothing in Draw, Reference, or the Journal is paywalled.
- **State of the world:** Settings exist (#29); one free deck (#25).

## Output Format

One pull request containing:

- [ ] Catalog and active-deck tests with the fake provider
- [ ] A rule, checked by the archive guard, that keeps the test deck out of release builds
- [ ] No drive-by changes unrelated to the goal

## Examples

With the fake provider owning `premium-test`, choosing it makes Draw and Reference use it, and it is still active after relaunch.

## Constraints

**Scope fence:** No StoreKit (#46), no theming (#44), no locked previews (#45).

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #43`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
