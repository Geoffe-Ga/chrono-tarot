# ADR-0033: The widget reads the journal read-only, the app reloads it, and a tap only shows

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-24 |
| **Decided by** | The implementer of #55, recorded for the owner |
| **Amends** | [ADR-0028](0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md): what the `Widgets` module may import. [ADR-0024](0024-the-journal-and-settings-live-in-the-app-group.md): where the code names the App Group |

## Context

The card of the day shows in complications and the Smart Stack (FR-SYS-4). The journal is its only record ([ADR-0032](0032-the-journal-is-the-only-record-of-the-card-of-the-day.md)), and lives in the App Group ([ADR-0024](0024-the-journal-and-settings-live-in-the-app-group.md)). The extension is another process with a small memory budget, may run before the wearer has unlocked the watch, and may be newer or older than the store it finds. Nothing may be drawn unless the wearer asks (FR-DAY-3). The spec leaves open how the extension reads, what it shows when it cannot, when it changes, what a tap does, and what shows on a locked watch.

## Decision

**A reader that cannot write.** `JournalReader` in the Journal module opens the store with saving turned off and no migration plan, reads the daily entries of a range of dates, and lets the store go. It has no method that writes, creates or migrates. `Widgets` therefore imports `Journal` and `TarotCore` beside `DesignSystem`. It still links no deck, draw or feature module. The rule for which entry is today's, `[JournalEntry].cardOfTheDay(at:in:)` over `DailyCardPeriod`, is shared by Draw's service and the widget. `JournalLocation` in Journal names the App Group and the store's directory once for both processes, and `scripts/xcodeproj/check.py` compares that name with the entitlements.

**Three states, and one of them is "not known".**

| The journal | The widget |
| --- | --- |
| holds today's card | shows it |
| holds none for today, or the app has never made one | invites: "Draw today's card" |
| cannot be read: no App Group container, before the first unlock, damaged, a newer or older schema, or no write-ahead log | says "Card of the day", and in the rectangular family "Open ChronoTarot to check"; VoiceOver reads both in every family. It never says that no card was drawn. It asks again after 30 minutes |

**The timeline holds the change.** With a card, it has two entries: the card now, and the invitation when the card's day ends. With none, it has the invitation. WidgetKit is told to ask again at that end, or at the next local midnight, found with the injected calendar on days of 23, 24 and 25 hours.

**The app reloads the widget through one seam.** The composition root takes a `reloadWidgets` closure. The one journal store is wrapped in `WidgetReloadingJournalStore`, which calls it after a daily card is saved and after any delete succeeds, whichever screen or intent asked. The root also calls it on a new day, zone or clock while the app runs, and whenever the app comes to the front. Live, it reloads the timeline and the Smart Stack relevance through `WidgetCenter`. An ordinary draw, a note and a failed write reload nothing.

**A tap shows and never draws.** The widget's URL is `chronotarot://card-of-the-day`, followed by the entry's identifier when a card shows. WidgetKit hands it to the app itself, so no URL scheme is registered and no other app can open one. AppShell parses it strictly:

- A card opens as its entry in the Journal, which has the art, meaning, stamp and note, and can show a card whose day has just ended.
- With no card, or one deleted since, Draw opens at its draw control, with the invitation if today has no card.
- If the journal cannot be read, Draw opens and says so.
- A note being written, or started while the journal is read for the card, stays open and the link is dropped, since following it would lose the draft.
- Any other URL is ignored.

**The card is private, the invitation is not.** The card's name, phase and stamp are marked `privacySensitive`, so watchOS redacts them where the wearer has chosen to hide sensitive complications. VoiceOver then reads the heading alone. Notes and meanings never enter an entry.

**Mornings are relevant.** `relevance()` offers the Smart Stack 6:00 to 10:00 on each of the next seven days that has no card yet. A date needs no permission from the wearer.

**Words and symbols only.** The extension loads no art, so its memory does not grow with the decks.

## Options considered

- **Open the store as the app does.** Core Data then migrates a store in place, or creates one, from the extension. In a test, opening a newer store without the read-only setting tried to.
- **A copy of today's card in the shared defaults, written by the app.** Cheap to read, but a second record that a delete or a restored journal could contradict, which ADR-0032 rules out.
- **Show the invitation when the journal cannot be read.** It would tell a wearer who has drawn that they have not.
- **Draw from the tap.** One tap fewer, but a touch on a watch face is easily an accident, and the card is saved and cannot be drawn again that day (FR-DAY-3).
- **Open the card in Draw.** Draw shows today's card only, so a tap just after midnight, or with the deck unavailable, would show something else.
- **Reload after every write.** Simpler, but it asks for a reload on each ordinary draw, some of them from the background, where WidgetKit counts them.
- **Art in the rectangular family.** It would need the deck modules and image decoding in the extension, for a picture some 60 points high.

## Consequences

- A wearer who flies west without opening the app may see the invitation from the old midnight until WidgetKit next asks, though Draw still has the card. A tap then opens Draw, which shows the card without drawing. Apple does not document a reload on a change of zone.
- A widget placed before the app has ever run invites, which is true: there is no card.
- A new schema version leaves the widget at "Open ChronoTarot to check" until the app has run and migrated the store. The app reloads it on coming to the front.
- A card its deck prints untitled reads as its numeral, as its entry saved it: the extension has no deck to ask.
- No UI test taps the widget. XCTest cannot place one on a watch face, and the watchOS 26.2 simulator refuses to open a `chronotarot` URL, even for an app that registers the scheme. AppShell's tests cover what each link does, and the widget's delivery of it is checked by hand on a watch.
- #56's control adds no reader or reload of its own: it can use these.
