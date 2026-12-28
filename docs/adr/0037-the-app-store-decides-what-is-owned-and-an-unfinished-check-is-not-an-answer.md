# ADR-0037: The App Store decides what is owned, and an unfinished check is not an answer

| | |
| --- | --- |
| **Status** | Accepted; the owner has not ruled on it and may reverse it |
| **Date** | 2026-12-27 |
| **Decided by** | The implementer of #46, recorded for the owner |

## Context

Issue #46 puts StoreKit 2 behind `EntitlementProvider` (ADR-0030) and `DeckSelling` (ADR-0035). StoreKit on the watchOS 26.2 simulator did five things that shaped the design:

- **A cancelled task is told that nothing is owned.** `Transaction.currentEntitlements`, read in a cancelled task, ended with no transaction although a deck was owned. SwiftUI cancels a view's task when the view closes, so this happens in ordinary use.
- **A purchase survives cancellation.** `purchase()` in a cancelled task went through, and so did `finish()`.
- **`Transaction.updates` listens only once its iterator is made.** An approval that came earlier never reached the running process.
- **A purchase the app made and did not finish is listed, and never sent again.** `Transaction.unfinished` had it, but `Transaction.updates` did not send it, in the same process or in a new one: not when it was the first thing asked, nor when its iterator was made before the test session was opened. [Apple's page for the updates](https://developer.apple.com/documentation/storekit/transaction/updates) says that they bring unfinished transactions once, at launch, and that `Transaction.unfinished` gives them at any time. Whether the real App Store does was not tried.
- **A declined request is never reported.** An Ask to Buy request that is declined sends nothing.

StoreKit does not work under `swift test` on the Mac: every call throws `StoreKitError.unknown`.

## Decision

**The rules are in DeckStore, and the calls in AppShell.** `StoreKitEntitlementProvider` holds every rule and asks a `DeckStorefront` four things: a price, a purchase, what is owned, and what arrives on its own. `StoreKitStorefront`, in AppShell's `Live` folder, is the one file that calls StoreKit, and it only translates. So `swift test` checks the rules over a scripted storefront, and the StoreKit tests (ADR-0036) check the translation.

**The library says what it sells.** `ownedDecks(among:)` takes the products, because the store knows products and the library knows which deck each one unlocks.

**A check cut short is not believed.** The provider answers it with the last whole answer, and tells nobody, since nothing changed. If there has been no whole answer, it says `DeckOwnership.unknown` and tells its listeners to ask again. The app's own task does, and nothing cancels that while the app is open, so there is a whole answer from then on and no more telling. The library then throws `ownershipUnknown` for whatever depends on a premium deck, and leaves the stored choice alone. The free deck needs no check, so it is always available. Only a cancelled task is ever told this. Every model ignores a cancelled task's failure, and Draw does not show today's card without its picture in one.

**What is finished:**

| Transaction | What happens |
| --- | --- |
| Verified non-consumable, for any product | Recorded, told to every listener, then finished |
| The same, revoked | Recorded as not owned, told, then finished |
| Unverified | Unlocks nothing and is left unfinished, so it is read again at the next launch |
| Any other type, such as a consumable | Unlocks nothing and is left unfinished |

A non-consumable for a product this version does not know is finished too. The store goes on listing it among the wearer's purchases, so nothing is lost. A consumable would be forgotten once finished. The app sells none.

**Nothing waits for a transaction to be finished.** In watchOS 27's test store the test that finishes a purchase never ended (#253). Which call hung is not known, but a wearer who has paid must not be left on "Buying". So the purchase is answered first, and `listen()` finishes each transaction beside the others, in the task that runs while the app is open. If the app goes before one is finished, it is read again at the next launch.

**Unfinished transactions are read, not waited for.** `StoreKitStorefront.followUpdates` makes the updates' iterator, then reads `Transaction.unfinished`, then follows the updates. In that order nothing falls between the two. One may be handed over twice, which changes nothing.

**The app listens while it is open.** The root view's task opens the provider's stream of changes, then listens to the store beside it.

**A Debug build uses the fake store, unless launched with `-ChronoTarotUITestStoreKit`.** Then it asks StoreKit, for a run by hand in the sandbox or from Xcode. No UI test passes it, because what is bought in the simulator outlives the launch. The archive guard fails a Release that holds the argument.

**The StoreKit tests run the app's own purchases too.** `StoreKitTests` links the package, and runs `StoreKitEntitlementProvider` over the real `StoreKitStorefront` on watchOS 26 (ADR-0036). All its suites are inside one serialized suite, because they share the simulator's one test store.

**Each ending has a state (IAP-6).** Waiting for approval replaces the Buy button. A failure, a missing connection and an unverified purchase each have a line above it. Cancelling says nothing. The wait ends when the deck is owned or Settings is opened again, since a decline is never reported.

## Alternatives rejected

- **Reading an unfinished check as "owns nothing".** At launch the free deck would replace the one the wearer paid for and chose.
- **Asking the store in a task of its own,** which nothing cancels. The project uses structured concurrency only (ARCH-8).
- **Finishing a purchase before answering it.** If finishing never ends, the page would say "Buying" for ever.
- **Finishing only products the app knows.** A purchase from a newer version would be handed over at every launch and never dealt with.
- **Waiting for ever after Ask to Buy.** A declined request would leave the deck impossible to buy.

## Consequences

- Two things are not shown by an automated test. A test cannot restart its own process, so the one for an unfinished purchase starts a second provider in the same process; across two processes it was checked once by hand (2026-12-27). And the test store keeps a bad signature for good, so only the scripted store shows that an unverified purchase counts once its signature holds.
- Asking again after a decline that was really still waiting sends a second request.
- What is owned is kept in memory only. Keeping it between launches and telling the wearer of a refund are #47's; [ADR-0039](0039-storekits-record-on-the-watch-is-the-ownership-cache.md) decides both.
- Restore Purchases (#47) added a fifth thing asked of the `DeckStorefront`: to fetch the purchases again. The same rules hold. What is owned is read afterwards, however the call ended, and a whole read stands as after any check, even if it lists fewer decks. A read cut short is not believed: it is never reported as "nothing found", and the listeners are told to ask again.
- `FreeDeckEntitlementProvider` moves to TestSupport, since no build of the app uses it.
