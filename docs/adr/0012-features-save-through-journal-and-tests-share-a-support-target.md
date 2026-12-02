# ADR-0012: Features reach the journal through Journal's protocol, and tests share a TestSupport target

| | |
| --- | --- |
| **Status** | Accepted; the owner may reverse it |
| **Date** | 2026-12-02 |
| **Decided by** | The implementer of #16, recorded for the owner |

## Context

Issue #16 threads the first draw from a stub deck into the journal. Two questions had no answer in the spec.

1. **Where the journal's protocol lives.** Section 9.2 lets a feature import `TarotCore`, `DesignSystem` and "service protocols", and ARCH-2 says features depend on protocols, never on SwiftData or StoreKit types. Draw has to save and Journal has to list, so both need a `JournalStore` protocol. DrawService, the one draw-then-save path, arrives with the engine in #26.
2. **Where the seeded generator lives.** Section 9.3 injects "a seeded generator" in tests, and the Draw, Journal and AppShell tests all need one, or a journal that fails. SwiftPM does not let a test target depend on another test target. RNG-1 and RNG-6 forbid a seeded generator in the app.

## Decision

- The `Journal` module defines `JournalEntry`, `JournalError`, the `JournalStore` protocol, and `InMemoryJournalStore`. `DrawFeature` and `JournalFeature` depend on `Journal` for that protocol, and on nothing else in it. `Package.swift` lists these edges in one `services` table, so each one is visible.
- A `TestSupport` library target holds the test doubles: `SeededGenerator` (SplitMix64) and `FailingJournalStore`. No product and no other module depends on it. Only test targets do, so it never reaches the app. The coverage gate holds it to 100%, because a double no test exercises is dead and a wrong double makes every test that uses it wrong.

## Options considered

- **Journal's protocol in `Journal` (chosen).** It follows the table: the store's module owns its protocol. When Epic 5 adds SwiftData to `Journal`, features still see only the protocol, but they will link a module that imports SwiftData. If that matters, the protocol moves to a small module of its own then.
- **The protocol in `TarotCore`.** It avoids the new edges, but puts journal types in the domain module, whose job is cards, decks and the engine (9.2).
- **A copy of the seeded generator in each test target that needs one.** No new target, but three copies of one algorithm, which drift.
- **The seeded generator in `TarotCore`.** It would ship in the app, against RNG-1 and RNG-6.

## Consequences

- #26's DrawService becomes the one save path. DrawFeature then depends on DrawService's protocol, and its `Journal` edge goes away.
- A new test double goes in `TestSupport`, with a test there, and the coverage gate holds it to 100%.
- QE-8 asks for a launch argument that selects a fixed seed. That would put a seeded generator in the app, which RNG-1 and RNG-6 forbid, so this ADR does not decide it. The UI test reads the card it drew and needs no seed. The owner rules on QE-8.
