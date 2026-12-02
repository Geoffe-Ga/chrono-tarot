# feat(store): buy decks with StoreKit 2 and cover every purchase outcome in tests

## Role

You are a senior watchOS engineer experienced with StoreKit 2 (`Product`, `Transaction`, StoreKit configuration files, `SKTestSession`) and Swift 6 concurrency.

## Goal

The live `EntitlementProvider` reads `Transaction.currentEntitlements`, follows `Transaction.updates`, and buys through `Product`, with distinct states for success, cancel, pending (Ask to Buy), failure, and offline, all tested against a StoreKit configuration file in the repository.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #45 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §10.2 IAP-1, IAP-2, IAP-6; §10.4 IAP-9, IAP-10; §5 Purchases
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DeckStore/`: `StoreKitEntitlementProvider`
  - `App/ChronoTarot Watch App/Products.storekit`: every product (IAP-9)
  - `App/ChronoTarotUITests/ or a StoreKit test target`: `SKTestSession` tests
- **Prior decisions:** IAP-1: one non-consumable per premium deck (a §15 default). StoreKit is the only path to Apple (CLAUDE.md non-negotiable 2).
- **State of the world:** The fake provider and locked decks exist (#43, #45).

## Output Format

One pull request containing:

- [ ] Tests for purchase, cancel, pending, and failure (IAP-10)
- [ ] System success and failure haptics (UX-5)
- [ ] The one purchase in the §12.3 App UI tests
- [ ] No drive-by changes unrelated to the goal

## Examples

With the session set to Ask to Buy, buying shows "Waiting for approval" and the deck stays locked until the transaction is approved.

## Constraints

**Scope fence:** Restore, refund, and the offline cache are #47.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #46`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
