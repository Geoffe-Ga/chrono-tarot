# ADR-0006: Decks ship inside the app and are unlocked by purchase

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d3-deck-delivery`) |

## Context

A deck is budgeted at about 5 MB of art. The question was how a purchased deck reaches the watch.

Apple offers no hosted delivery for watchOS. The Background Assets framework does not list the platform, and on-demand resources are deprecated in watchOS 27 with no watchOS replacement named. So the alternatives were to ship every deck inside the app, or to run a download service.

ChronoTarot's promise is that it works offline and has no server.

## Decision

Every deck ships inside the app. A purchase unlocks a deck; it does not download one.

## Options considered

- **Bundle and unlock (chosen).** The offline promise has no exceptions, there is no server, and a purchase takes effect at once.
- **Download on purchase.** No limit on the catalogue and a smaller app, but it needs a file host run indefinitely, puts network code in the app, and lets a wearer pay and then fail to download on a weak connection.
- **Build both now.** Pays the whole cost of downloading before any deck needs it.

## Consequences

- The lint rule `no_networking` holds everywhere, with no carved-out module.
- Decks share App Store Connect's 75 MB ceiling for watchOS apps. With a 60 MB budget for the whole app and 5 MB a deck, there is room for about ten. CI checks both numbers.
- A locked deck's art is in the app bundle. That is harmless for public-domain art. A licensor of a modern deck may object, which is one reason a licensed deck could need the download path.
- Features read decks through a `DeckSource`. Version 1 has one implementation, which reads the bundle. A downloaded-deck source can be added behind it later without touching the features.
- The privacy label stays "Data Not Collected" with nothing to explain.
