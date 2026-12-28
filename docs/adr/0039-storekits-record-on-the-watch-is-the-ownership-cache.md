# ADR-0039: StoreKit's record on the watch is the ownership cache

| | |
| --- | --- |
| **Status** | Accepted, on a condition that is not yet met: a check in Airplane Mode on a real watch, before the first release |
| **Date** | 2026-12-28 |
| **Decided by** | The owner, on 2026-12-28 (04:46 UTC), for the cache: "Yes, use Apple's record". The rest is the implementer's of #47, and the owner may reverse it |

## Context

IAP-3 said that ownership is cached on the watch, so that an owned deck opens with no connection. The app stored nothing of its own. It asks StoreKit each time, and remembers the answer only while it runs (ADR-0037). Issue [#47](https://github.com/Geoffe-Ga/chrono-tarot/issues/47) asked for a cache, and for the wearer to be told when a refund takes away the deck in use (IAP-4).

StoreKit keeps a record of its own. What Apple says of it:

- [`AppStore.sync()`](https://developer.apple.com/documentation/storekit/appstore/sync()): "StoreKit automatically keeps up to date transaction information and subscription status available to your app."
- [WWDC22, session 110404](https://developer.apple.com/videos/play/wwdc2022/110404/): at launch, "use the data readily available, on device, to proactively check for the transactions".
- [WWDC21, session 10114](https://developer.apple.com/videos/play/wwdc2021/10114/): "No internet connection is necessary in order to validate these JWS signatures."

That suggests an owned deck opens offline. No page found promises it, and none speaks of the watch. [The page for `currentEntitlements`](https://developer.apple.com/documentation/storekit/transaction/currententitlements) says nothing about being offline. The sequence does not throw, so a failed read would look like "owns nothing". Nobody working on this had a watch, and Apple's test store has no failure to plant in entitlements.

## Decision

**The app keeps no copy.** StoreKit's record is the cache, and the provider goes on asking it each time.

**No release until a person has checked it on a watch.** The steps are in the [release checklist](../release-checklist.md). If an owned deck is ever locked there while offline, this decision is reversed: the copy described below is built first, and the check is run again. #47 stays open until the check has passed. It covers one watch and one version of watchOS, not all of them.

**A restore is judged by what is owned afterwards,** not by how the call ended. A deck may arrive although the call failed. A call that succeeded may have found nothing. And a call cancelled as Settings closes goes on without the app. ADR-0037 has the rest.

**The wearer is told once that a deck is gone.** The lost deck is the one they chose and no longer own. What they own being unknown is not a loss. The notice is an alert over whichever page shows, and:

- It names no refund. The app cannot tell one from another Apple Account, or from a store that lists nothing, and its words hold for each.
- It counts as told when the wearer closes it, not when it appears. The decks told of are a list in the settings (`toldLostDecks`). A deck leaves the list once it is owned again, so a second loss is told too.
- It waits while a card is drawn and turned over, and while Settings, card detail, a note or a question to delete is open.
- It waits for Draw to have read its deck. The Decks list is not read at launch, so the check reads the decks itself.
- It is dropped if the deck comes back, or if the wearer chooses another, before they have seen it.
- The stored choice is not touched (ADR-0030), so a deck restored is in use again.

## If the check fails: a copy of our own

- **What is stored:** the product identifiers of the decks owned, as one more list in the App Group's defaults (`SettingList`). The Keychain would gain little, since the art is in the bundle anyway.
- **Who writes it:** `StoreKitEntitlementProvider` alone, through a protocol of its own that DeckStore declares and AppShell meets over the settings. It writes after a whole read, and after each verified transaction it settles. It never writes after a read cut short.
- **How the two are combined:** a deck is owned if StoreKit lists it or the copy holds it. StoreKit listing nothing never empties the copy, or the copy would be useless in the one case it exists for.
- **What removes a deck:** evidence alone, which is a verified transaction for its product with a [`revocationDate`](https://developer.apple.com/documentation/storekit/transaction/revocationdate) and no later one without. `DeckStorefront` gains a question for it, answered from [`Transaction.all`](https://developer.apple.com/documentation/storekit/transaction/all) and asked only when the copy holds a deck that StoreKit does not list. `Transaction.updates` removes one too, as it does now.
- **At launch:** with a copy, a read cut short before any whole one answers with the copy, not with "unknown".
- **The notice** needs no change. It follows ownership, whoever answers.
- **What it costs:** a refund counts only once the revocation is seen. After a change of Apple Account the old decks stay, because the new account has no such transaction. And an edited copy unlocks a deck, which needs access to the app's container.
- **Tests:** a scripted store that lists nothing with a full copy; a revocation in `Transaction.all`; a purchase after a revocation; a read cut short with and without a copy; and a copy that names a product the app does not know.

## Alternatives rejected

- **Building the copy now.** It guards against a failure nobody has seen, and nothing here could show that it is needed. Nobody has the app yet, so the check comes before anyone can be harmed.
- **A line on Draw in place of an alert.** The wearer may open the app on a widget's card or in Reference.
- **Telling of every deck lost.** One not in use is listed as not owned, and nothing the wearer sees has changed.
- **Marking the loss as told when the alert appears.** The app may close before it is read.

## Consequences

- If StoreKit lists nothing on some watch or after some update, a wearer who paid sees the free deck and the notice, until StoreKit lists the deck again.
- Someone who chose a deck that later leaves the app is not told, because the app no longer knows its name. The library logs it.
- What the check needs, such as how to refund a sandbox purchase of a watch-only app, is not known here.
