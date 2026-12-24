# ADR-0031: A card entity is a position and a name, and the app target holds the App Shortcuts

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-24 |
| **Decided by** | The implementer of #52, recorded for the owner |

## Context

Issue #52 adds the "Look up a card" App Intent, a text-only card entity, and App Shortcuts phrases for both intents (FR-SYS-2, FR-SYS-3). ADR-0029 settled the process an intent runs in and how it reaches the app's services. It left open:

- **What a card entity holds.** The system may keep an entity's identifier in a saved shortcut for good. The wearer may change deck after that (FR-DECK-2), and watchOS 27 limits an app's entities to 10 MB in total.
- **What a saved card answers** when it no longer exists, or when no deck can be opened.
- **Where the shortcuts and their phrases live.** The issue puts `ChronoTarotShortcuts` in `AppShell/Intents/`.
- **How the system learns the names a phrase may hold**, and when they change.

## Decision

**An entity is a position identifier and a name.** `CardEntity.id` is the card's position, such as `swords.03`, which is the same in every deck (docs/SPEC.md 8.1). The name is the one VoiceOver uses (8.5). It holds no meaning, no deck and no image. The intent reads the meaning from the active deck when it runs, so a shortcut saved under one deck answers from the deck that is active later. A test requires every stored part to be a string and holds a whole deck to 8 KB; the decks in the repository take between 2.9 and 3.9 KB.

**Lookups go through `IntentLookups`, which holds only `DeckBrowsing`.** The composition root builds it over its one deck library and registers it beside `IntentDraws`. That protocol has no draw and no journal (ADR-0021), so a lookup can record nothing. It keeps no deck: each call asks for the active one. The search is Reference's own `CardSearch`, and all 78 cards are suggested, in Reference's order.

**Each failure has an answer in the app's own words.**

| Case | What happens |
| --- | --- |
| The deck a card was chosen from is gone or no longer owned | The position is in every deck, so the active deck answers |
| The identifier names no card this version knows | The query leaves it out, as [Apple asks](https://developer.apple.com/documentation/appintents/entityquery), so the system has no card and asks for one. If such a card still reaches the intent, it answers that the card is no longer in ChronoTarot |
| No deck can be opened when a saved shortcut runs | The query still finds the card by its position, under the name "Card", so the intent runs and says the deck could not be opened |
| No deck can be opened when cards are listed or searched | The query throws an error with its own words, because an empty list would say there are no such cards |

**`ChronoTarotShortcuts` is in the app target.** Built with Xcode 26.3 from `AppShell`, the provider reached that module's own App Intents metadata, but the app's metadata listed no App Shortcuts, so the system would have offered none. From the app target both are listed. The intents and the entity stay in `AppShell`. Apple's [App Shortcuts](https://developer.apple.com/documentation/appintents/app-shortcuts) page says the provider may be in a Swift package; the build shows otherwise for this one.

**The phrases and titles are in the app target's catalogs.** The system reads phrases from a String Catalog named `AppShortcuts` ([WWDC23, Spotlight your app with App Shortcuts](https://developer.apple.com/videos/play/wwdc2023/10102/)). The build refuses a title that names another bundle, so the two titles are in the app's own `Localizable.xcstrings`; ADR-0019 allows the app target a catalog for its own words. Tests keep both catalogs in step with the source and with the intents' titles.

**A phrase holds the app's name and at most one card.** Apple requires the first and allows one parameter, whose values must be known ahead of time ([WWDC22, Implement App Shortcuts with App Intents](https://developer.apple.com/videos/play/wwdc2022/10170/)). One phrase for each intent has no parameter; Siri then asks which card.

**The app refreshes the card names once Draw has read a deck.** Apple asks an app to call `updateAppShortcutParameters()` whenever a phrase's values change, which makes the system ask the query for its suggestions again (both sessions above). The app calls it from a task keyed on `ShortcutsRefresh`: whether Draw has read its deck, and the active deck's identifier (ADR-0030). So it runs at launch and again when another deck is active, even one of the same name. It also runs once when the Decks list is first read, which changes nothing. It waits for Draw because the system's query reads the deck too, and must not use up a failure meant for Draw's first read (QE-8).

## Options considered

- **The meaning in the entity.** Shortcuts could pass it on to other actions, but a saved shortcut could show one deck's name beside another's words, and the payload would grow with the text.
- **The deck in the identifier**, such as `waite-smith-1909/swords.03`. A saved card would then stop working when its deck was refunded or removed.
- **Throwing from the intent.** App Intents words a thrown error for itself (ADR-0029).
- **An `AppIntentsPackage` to carry the provider from `AppShell`.** ADR-0028 rules one out, because `swiftlint analyze` refuses a type nothing references. It was not tried.
- **Refreshing in `ChronoTarotApp.init()`.** It would read the decks on every background launch, before Draw.

## Consequences

- On the watchOS 26.2 simulator, a throwaway UI test opened ChronoTarot and closed it, then opened the Shortcuts app. It listed "Draw a card" and one "Look up … in ChronoTarot" for each of the 78 cards. Tapping one, with ChronoTarot not running, showed the card's name and upright meaning, and ChronoTarot stayed in the background.
- Until the app has been opened once, the system may not know the cards' names. The phrases that name no card do not depend on them.
- A phrase added to `ChronoTarotShortcuts` must be added to `AppShortcuts.xcstrings`; a test fails otherwise.
- What the system says when a saved card is left out of a query's answer, and Siri's hearing of the phrases, of card names and of the app's name, need a device to check.
