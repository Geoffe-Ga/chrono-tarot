# feat(store): restore purchases, relock on refund, and cache ownership offline

## Role

You are a senior watchOS engineer experienced with StoreKit 2 (`Product`, `Transaction`, StoreKit configuration files, `SKTestSession`) and Swift 6 concurrency.

## Goal

Restore Purchases works from Settings and every locked deck, a refund or revocation relocks the deck and, if it was active, switches to the free deck and tells the wearer, and an owned deck opens with no connection from a cached entitlement.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #46 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §10.2 IAP-3, IAP-4, IAP-5; IAP-10 (restore, refund); FR-SET-1 (Restore row)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DeckStore/`: restore, revocation handling, ownership cache
  - `Packages/ChronoTarotKit/Sources/DecksFeature/`: Restore row; fallback notice
- **Prior decisions:** FR-JRN-10: entries from a relocked deck stay readable.
- **State of the world:** Purchase works (#46).

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- StoreKit's entitlement behaviour offline, on a real device in Airplane Mode (IAP-3).

## Output Format

One pull request containing:

- [ ] StoreKit tests for restore and refund
- [ ] Cache tests with the provider offline
- [ ] A device test report from Airplane Mode in the PR
- [ ] No drive-by changes unrelated to the goal

## Examples

Refunding the active test deck in the session switches to Waite–Smith (1909) and tells the wearer the deck is no longer available.

## Constraints

**Scope fence:** No server-side receipt validation; there is no server.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #47`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
