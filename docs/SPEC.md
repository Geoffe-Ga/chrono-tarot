# ChronoTarot specification

| | |
| --- | --- |
| **Status** | Ready for decomposition. The eight scoping decisions are settled and recorded as [ADRs](adr/README.md); see [section 15](#15-decisions). |
| **Date** | 2026-12-02 |
| **Supersedes** | Wrist Arcana ([`Geoffe-Ga/wrist-arcana`](https://github.com/Geoffe-Ga/wrist-arcana)), as a rewrite, not a port |
| **Decompose with** | the `spec-decomposition` skill |

**How to read this.** Requirements have IDs (`FR-DRAW-1`, `NFR-3`) so issues can cite them. Where a requirement follows from a recorded decision it cites the ADR, for example (ADR-0006). Platform facts were checked against Apple's documentation on the date above and are listed with sources in [Appendix B](#appendix-b-platform-facts-and-their-sources); anything that could not be checked is marked *verify* and assigned to an epic.

## 1. Summary

ChronoTarot is a tarot app that exists only on Apple Watch. It serves two short moments:

1. **Reference.** Someone reading with a physical deck turns over a card and wants its meaning. They raise their wrist, find the card, and read.
2. **Draw.** Someone without a deck wants a card. The watch draws one with a cryptographically secure generator, reveals it, and keeps it in a private journal.

Three properties define the product and are enforced by the build, not by convention:

- **Wrist only.** No iPhone app, no companion, no account.
- **Offline.** Art, meanings, and the journal live on the watch. The app makes no network request of its own.
- **Trustworthy draws.** Every draw comes from the operating system's secure random generator, with no bias and no hidden memory.

It is built with the watchOS 27 SDK, runs on watchOS 26 and later, and uses Liquid Glass throughout. Its architecture lets additional decks be sold as in-app purchases without changing code.

## 2. Background: what Wrist Arcana taught us

### 2.1 The rejection

Wrist Arcana was rejected by App Review as derivative of apps already on the store. The governing text is guideline 4.3(b), which names the category:

> Certain kinds of apps, such as dating, flashlight, sound effects, wallpaper, simple timers, and fortune telling, are well established on the App Store and we will not accept new submissions unless they offer a meaningfully different or improved experience.

So the bar is explicit: a tarot app is accepted only if it is *meaningfully different or improved*. ChronoTarot's answer is in [section 13.1](#131-the-case-for-guideline-43b). Quality is half of that answer, which is why this spec spends as much space on engineering standards as on features.

### 2.2 What to keep

- **Offline-first.** Everything bundled, nothing fetched.
- **The flow.** Three side-by-side areas (Reference, Draw, Journal) with Draw in the middle; draw, then a full-height card, then detail and a note.
- **The feature set.** Single-card draw, full reference with upright and reversed meanings and keywords, a journal with notes, Siri and Shortcuts, and the dormant multi-deck idea.

### 2.3 What went wrong in the code

Each item is something found in the Wrist Arcana source. Each is now prevented by a named mechanism, so the rewrite cannot repeat it by accident.

| Defect in Wrist Arcana | Where | Prevented here by |
| --- | --- | --- |
| Save errors thrown away with `try?`, so a failed delete or note edit looks like success | `HistoryViewModel` | lint rule `no_silent_try`; FR-JRN-9 |
| `fatalError` if the database cannot open, and the database is deleted when a migration fails | `WristArcanaApp` | lint rule `no_fatal_error`; NFR-9 (never destroy the journal) |
| Two repositories each parse the same JSON file, and views construct them through default arguments, so the file is re-read whenever a view is rebuilt | `CardRepository`, `DeckRepository`, `DrawCardView` | one `DeckLibrary`, built once in the composition root ([9.3](#93-composition-and-dependencies)) |
| A 100 ms sleep "to avoid publishing errors", and a fixed half-second sleep inside the draw | `HistoryViewModel`, `CardDrawViewModel` | lint rule `no_unstructured_sleep`; injected clock |
| Siri draws a card by building a view model, so the voice path waits for a UI animation delay | `DrawCardIntent` | `DrawService` shared by UI and intents ([9.2](#92-modules)) |
| The no-repeat memory lives in one view model and resets whenever that object is recreated; the Siri path never sees it | `CardDrawViewModel` | defined draw rules ([section 11](#11-randomness)) (ADR-0003) |
| A sheet binding whose setter ignores dismissal, and a sheet, a full-screen cover, and an `onChange` handler passing state between them | `HistoryView`, `DrawCardView` | one navigation model per feature ([9.5](#95-state-and-navigation)) |
| Literal colours, fixed point sizes, and `GeometryReader` arithmetic for layout | most views | lint rules `no_hardcoded_colors`, `no_hardcoded_fonts`; DesignSystem tokens |
| `print` for logging | `StorageMonitor`, `DeckRepository` | lint rule `no_print`; `os.Logger` |
| `ObservableObject` and optional view models created in `.task` | all view models | lint rule `no_observable_object`; `@Observable` |
| Card art is not in the repository, so a clean clone cannot build the shipping app | `.gitignore` | art is committed with the deck pack ([8.3](#83-deck-packs)) |
| Keywords were machine-split from sentences ("A Leap Of Faith Into The Unknown With Optimism") | `DecksData.json` | content review and validation ([8.5](#85-validation)) (ADR-0004) |
| A device-wide storage monitor warns about disk space the app does not control | `StorageMonitor` | removed; the journal is small and bounded by design |
| Coverage gate at 50%, one test file excluded from lint, a UI test step marked `continue-on-error` as "flaky", sleeps between suites | CI and config | [section 12](#12-quality-engineering); no retries, no exclusions |
| The README calls the app a "companion" | `README.md` | the README leads with wrist-only |

## 3. Goals, non-goals, and success criteria

### 3.1 Goals

- **G1.** Be accepted on the App Store as a meaningfully different, improved tarot experience.
- **G2.** Make card lookup fast enough to use mid-reading with one hand busy.
- **G3.** Make a draw that a sceptical user can trust: secure, unbiased, explainable.
- **G4.** Work fully without a connection.
- **G5.** Sell additional decks without shipping new code for each.
- **G6.** Hold a quality bar a reviewer can see and a maintainer can keep: strict lint, deterministic tests, no suppressions.
- **G7.** Feel native to watchOS 26 and 27: Liquid Glass, Digital Crown, Double Tap, Smart Stack, complications.

### 3.2 Non-goals

- An iPhone, iPad, or Mac app, or any companion.
- Accounts, sign-in, or a server.
- Sync between devices in version 1 (a default; see section 15).
- Social features or sharing readings.
- Decks that are not 78-card tarot (oracle, Lenormand) in version 1. The data format leaves room for them.
- User-imported decks.
- Languages other than English in version 1. Strings and content are localizable from the first commit.
- Predictions or advice. Copy describes what cards traditionally mean; it does not tell the wearer what will happen.

### 3.3 Success criteria

| ID | Criterion | How it is measured |
| --- | --- | --- |
| S1 | Any card's meaning is on screen within three interactions of opening Reference, on every watch watchOS 26 runs on, at the default text size. One turn of the Crown, of any length, counts as one interaction. The meaning is on screen when its first line shows as detail opens, with no scroll (owner ruling on #36, 2026-12-12) | UI test that counts interactions for the worst-case card, the last card of the largest group (`major.21` in the development pack), on the 46 mm and the 40 mm simulators |
| S2 | From launch, one tap or one Double Tap produces a revealed card | UI test |
| S3 | Every feature except buying and restoring works in Airplane Mode | manual test on a device in Airplane Mode, recorded per release |
| S4 | The repository contains no lint suppressions, and `scripts/check-all.sh` passes | CI |
| S5 | CI has no retries, no `continue-on-error`, and no sleeps | workflow review; zizmor and actionlint |
| S6 | Coverage thresholds in [12.3](#123-tests) are met | CI |
| S7 | The installed app stays under the size budget in NFR-4 | CI check on the archive |
| S8 | App Review approves the app | App Store Connect |

## 4. People and their jobs

**The reader with a deck.** Has cards on a table and a client or a journal in front of them. Hands are busy. Wants: find *this* card now, read the upright or reversed meaning, glance at keywords, put the wrist down. Does not want: animation in the way, a draw button, a sign-in.

**The drawer without a deck.** On a train, at a desk, before a meeting. Wants: a card, drawn fairly, with a moment of ceremony, and a place to jot a thought. Wants to see what they drew last week.

Both expect the watch to work with no phone nearby and no signal.

## 5. Platform and constraints

| Topic | Requirement |
| --- | --- |
| Operating system | watchOS 26.0 minimum, built with the watchOS 27 SDK. Every change is tested on both watchOS 26 and watchOS 27 (ADR-0001), but for the tests of StoreKit itself, which run on watchOS 26 alone (IAP-10) |
| Tools | Xcode 27, Swift 6 language mode. Xcode 27 includes Swift 6.4 ([Appendix B](#appendix-b-platform-facts-and-their-sources)). The package declares `swift-tools-version: 6.2`, so Xcode 26.3 also builds it |
| UI | SwiftUI only. No WatchKit interface controllers; `WKExtension` and `WKExtensionDelegate` are deprecated in watchOS 27 |
| App structure | One watch app target, one widget extension embedded in it, and the empty iOS container target the App Store requires for watch-only apps ([13.5](#135-distribution)). The extension links the package's `Widgets` module alone and shares the watch app's App Group ([ADR-0028](adr/0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md)). That is what ships. The project also holds the test targets: the UI tests, and the StoreKit tests with the empty watch app they run in ([ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)) |
| Third-party code | None at runtime. Apple frameworks only |
| Network | None from app code. StoreKit talks to Apple on the app's behalf |
| Persistence | SwiftData for the journal, in an App Group container so the widget extension and intents can read it. The group is `group.com.creekmasons.ChronoTarot` (owner ruling on #37), and the store is `Journal.store` in the container's `Library/Application Support/` ([ADR-0024](adr/0024-the-journal-and-settings-live-in-the-app-group.md)) |
| Purchases | StoreKit 2 |
| Size | 75 MB, uncompressed and after app thinning, is App Store Connect's limit for watchOS apps; see NFR-4 |
| Bundle identifiers | `com.creekmasons.ChronoTarot` (container) and `com.creekmasons.ChronoTarot.watchkitapp` (watch app), confirmed by the owner on #13; `com.creekmasons.ChronoTarot.watchkitapp.widgets` (widget extension), derived from the watch app's as an extension's must be ([ADR-0028](adr/0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md)) |

## 6. Experience

### 6.1 Structure

Three areas sit side by side, as in Wrist Arcana. Draw is in the middle and is where the app opens.

```text
   Reference   <->        Draw        <->     Journal
       |                   |                     |
   suits / search       reveal               day groups
       |                   |                     |
   cards in suit       card detail  <------  entry detail
       |                   |
   card detail         note editor
```

In all three areas, a tap on the art in card or entry detail opens it at the full width of the screen ([section 15](#15-decisions), #280).

A gear at the top left of Draw, level with the clock ([ADR-0043](adr/0043-draws-controls-lie-level-with-the-clock.md)), opens **Decks and Settings** in a sheet: the switches first ([ADR-0020](adr/0020-settings-live-in-their-own-module.md)), then the decks ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)).

On watchOS 27, a paged `TabView` reports a new selection only after the swipe passes halfway; watchOS 26 reports it as soon as the swipe starts. Nothing may depend on when the selection changes during a swipe, so the same code is correct on both.

### 6.2 Design language: Liquid Glass

Liquid Glass belongs to the control layer, which floats over content. Card art is content. The rules, taken from Apple's guidance:

- **DS-1.** Glass goes on controls and navigation: the draw control, toolbar buttons, chips, the deck picker. Never on card art or body text.
- **DS-2.** Use the system styles first: `.buttonStyle(.glass)`, `.buttonStyle(.glassProminent)`, and standard toolbars, which adopt glass on their own.
- **DS-3.** Custom glass uses `glassEffect(_:in:)`, grouped in a `GlassEffectContainer`, applied after other appearance modifiers. Keep the number of containers on screen small.
- **DS-4.** Do not stack glass on glass.
- **DS-5.** Clear glass over art (`Glass.clear`) always has a dimming layer beneath it so text stays legible.
- **DS-6.** Tint carries meaning. The active deck supplies the accent, so each deck recolours the interface. Text must read on the deck's colours, so the interface wears them darkened or lightened as far as that takes, and no further ([ADR-0040](adr/0040-the-interface-colours-are-derived-from-the-decks-theme.md)). Destructive buttons stay red and warnings orange with every deck.
- **DS-7.** Every colour, type style, spacing value, duration, and haptic is a DesignSystem token. Features contain no literals.

### 6.3 Where the app shows off

| Moment | Effect | API (available from watchOS 26.0 unless the row says otherwise) |
| --- | --- | --- |
| The draw control at rest | A raised, round glass button tinted by the deck, the orb: domed, with cards on it, on a base with a soft shadow. Under a finger it sinks onto the base and dims, and with Reduce Motion it only dims | `glassEffect(.regular.tint(_:), in: .circle)`, `ButtonStyle` |
| Drawing the eye to it | A glimmer crosses the orb every 4 s, and every second one ends in a small burst of sparks. Nothing moves under Reduce Motion, in Always On, while the app is not active, behind a sheet, on another page, or while a draw runs | `TimelineView`, `Canvas` |
| Pressing draw | The orb morphs into the card's outline, in 0.35 s before the reveal's own 1.2 s (UX-1). A tap, or quick reveal, skips the morph with the reveal | `GlassEffectContainer`, `glassEffectID(_:in:)`, `glassEffectTransition(_:)` |
| Reveal | The card turns over in 3D with a light sweep and a haptic | `rotation3DEffect`, `sensoryFeedback(_:trigger:)` |
| Behind the orb | A slow gradient in the deck's colours, drifting over 20 s and at rest under Reduce Motion | `MeshGradient` |
| Card detail | Art extends under the toolbar; controls blur content at the scroll edge | `backgroundExtensionEffect()`, `scrollEdgeEffectStyle(_:for:)` |
| Keywords | Glass chips in the deck's dark surface colour, that flow and merge when close | `GlassEffectContainer(spacing:)` |
| Card frames | Corners concentric with the display | `GeometryProxy.concentricCornerRadii` on watchOS 27; a DesignSystem corner token on watchOS 26 |
| Changing decks | The whole interface retints at once, with no animation | `tint(_:)` and DesignSystem's `DeckLook` in the environment, derived from the deck manifest (ADR-0040) |

A zoom transition from a list thumbnail to the full card (`matchedTransitionSource` with `navigationTransition`) was wanted if the zoom style is available on watchOS. Verified in #36: the watchOS 26.2 SDK declares `NavigationTransition.zoom(sourceID:in:)` from watchOS 11, and it compiles, but on the watchOS 26.2 simulator a card opened from a group's row with it still slides in as the plain push, the list blurring behind it; it never grows out of the row. Reference therefore uses the plain push. Try again on a device or a later runtime before adding it.

### 6.4 Motion, haptics, and input

- **UX-1.** The reveal lasts at most 1.2 seconds and a tap skips it. A setting offers a quick reveal with no ceremony.
- **UX-2.** With Reduce Motion on, morphs and 3D turns become cross-fades. With Reduce Transparency or Increase Contrast on, custom glass falls back to opaque token colours. System glass adapts by itself.
- **UX-3.** Double Tap draws a card on the Draw area (`handGestureShortcut(.primaryAction)`): at the draw control, and again on a revealed card, whose new card turns over in the old one's place with no morph. On the deck-failure screen it presses Retry. It does nothing while a card is on its way, while a sheet is up, or on another page.
- **UX-4.** The Digital Crown scrolls lists, and in a suit it steps card to card with a detent haptic.
- **UX-5.** Haptics: one for the draw as the card begins to appear, one for the reveal as the card lands face up, a detent for Crown steps, and the system's success and failure patterns for saves and purchases. Quick reveal plays the reveal's haptic alone.
- **UX-6.** In Always On, animation stops, the gradient freezes, and note text is hidden (`privateNote()`, 15). A reveal under way completes at once, and the card on show stays on show.

### 6.5 Accessibility

- **A11Y-1.** Every control and image has a VoiceOver label. A drawn card reads as name, orientation, and deck.
- **A11Y-2.** All text uses text styles and reflows at the largest Dynamic Type size without truncating meanings.
- **A11Y-3.** Text over art or glass meets 4.5:1 contrast in both normal and Increase Contrast modes.
- **A11Y-4.** Nothing depends on colour alone. Reversed is shown by orientation and a label, not only tint.
- **A11Y-5.** Each screen passes an automated accessibility audit in UI tests, and a manual checklist per release covers what the audit cannot find ([docs/release-checklist.md](release-checklist.md)). `performAccessibilityAudit` runs on watchOS 26.2, but with planted faults it found only a button with neither label nor value and a button under about 20 points across. It missed a control with a value and no label, low contrast, fixed-size text, clipped text, text hidden from VoiceOver, and wrong traits. It also misses whatever is off screen, and in a scrolling screen a control that lies wholly in the safe area at its foot (#57). The tests run every audit type with no issue handler, so nothing it finds is filtered out.

### 6.6 Voice

The app is a reference and a ritual, not an oracle. Meanings are written as "traditionally associated with". There are no predictions, health claims, or financial claims. An About screen says the app is for reflection and entertainment.

## 7. Functional requirements

### 7.1 Draw

- **FR-DRAW-1.** The Draw area shows one prominent draw control and the active deck's name. The control says what it does by its look and its VoiceOver label, with no words beside it (15, #281).
- **FR-DRAW-2.** Activating it draws one card from the active deck using the draw engine ([section 11](#11-randomness)).
- **FR-DRAW-3.** Draws are upright unless the wearer turns reversals on in Settings. With reversals on, each draw is upright or reversed with equal probability (ADR-0003).
- **FR-DRAW-4.** The result is saved to the journal before the reveal finishes. If saving fails, the card is still shown and the wearer is told it was not saved.
- **FR-DRAW-5.** The reveal shows the card at full height. Tapping it, or the info button, opens card detail. Done returns to Draw. A vertical swipe puts the card away. A card left untouched for 8 seconds bounces with the word "Scroll" and a pointing finger to show it, until the wearer first swipes a card away ([section 15](#15-decisions)).
- **FR-DRAW-6.** Card detail shows the art, name, orientation, the meaning for that orientation, keywords, and the note with an add or edit action. Tapping the art opens it at the full width of the screen, scrolling by finger and Digital Crown, the way up it lies; closing it returns to card detail as it was.
- **FR-DRAW-7.** A second activation while a draw is in progress is ignored.
- **FR-DRAW-8.** A deck that fails to load produces an explanatory screen with a retry, never a crash and never a silent fallback card.

### 7.2 Reference

- **FR-REF-1.** Reference lists the five groups of the active deck (Major Arcana and four suits) with the deck's own names and card counts.
- **FR-REF-2.** Selecting a group lists its cards in tarot order with a thumbnail and name.
- **FR-REF-3.** Card detail shows art, name, number (Roman numerals for Major Arcana), group, upright meaning, reversed meaning, and keywords. Tapping the art opens it at full width, as in FR-DRAW-6.
- **FR-REF-4.** A control flips the detail between upright and reversed. The art rotates and the matching meaning comes first.
- **FR-REF-5.** Search finds cards by name, number, or keyword using dictation, scribble, or the keyboard. Results appear as the wearer types.
- **FR-REF-6.** The top of Reference shows the last few cards viewed, for returning to a card mid-reading.
- **FR-REF-7.** Reference never writes to the journal.
- **FR-REF-8.** In a locked premium deck, Reference shows the preview cards only ([section 10](#10-premium-decks)). The decks the wearer does not own are listed below the active deck's groups ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)).

### 7.3 Journal

- **FR-JRN-1.** The journal lists every saved draw, newest first, grouped by local day, each with thumbnail, name, orientation, time, and the start of its note.
- **FR-JRN-2.** The list loads in pages and stays smooth with 5,000 entries.
- **FR-JRN-3.** Entry detail shows the art, name, orientation, date and time, deck, the meaning as it was when drawn, and the note. Tapping the art opens it at full width, as in FR-DRAW-6.
- **FR-JRN-4.** A note can be added, edited, or deleted. Notes hold up to 500 characters; input is trimmed, control characters are removed, and runs of blank lines collapse.
- **FR-JRN-5.** One entry can be deleted by swipe.
- **FR-JRN-6.** Several entries can be selected and deleted together after a confirmation that states the count. Select is in view as the Journal opens, and Select All chooses every entry the journal holds, pages not loaded included.
- **FR-JRN-7.** All entries can be deleted after a confirmation that states the count and says it cannot be undone.
- **FR-JRN-8.** An empty journal explains how to make the first entry.
- **FR-JRN-9.** Every write reports failure to the wearer. No write fails silently.
- **FR-JRN-10.** An entry stays readable if its deck is later unavailable, because the entry stores the card's name, meaning, and orientation at the time of the draw. If the art is unavailable, a placeholder in the deck's colours is shown.

### 7.4 Decks and settings

- **FR-DECK-1.** Decks lists every deck in the catalog: the decks the wearer owns first, then the others, with the active one marked. It is part of the Settings screen. A deck that is not owned says so, and opens its page (FR-DECK-3).
- **FR-DECK-2.** Selecting an owned deck makes it active. The choice persists and applies to Draw, Reference, intents, and widgets. If the chosen deck is no longer owned or no longer in the app, the free deck is used and the choice stays stored, so the deck is active again if it returns. The wearer is told once when it is no longer owned (IAP-4). A card on show in Draw and every journal entry keep their own deck ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)).
- **FR-DECK-3.** A deck that is not owned shows its preview cards, description, price, and a buy button. The price comes from the store and is never written in the app; while it is not known, and when it cannot be had, the page says so and nothing can be bought ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)).
- **FR-SET-1.** Settings: reversals (off by default), quick reveal (off by default), Restore Purchases, and About, its last row: the version, the reflection-and-entertainment notice, that every draw is a fresh shuffle (ADR-0003), the privacy statement, and every deck's attribution (REL-6).

### 7.5 Card of the day

- **FR-DAY-1.** Once per local day the wearer can draw a card of the day. It uses the same engine and is saved to the journal marked as the daily card.
- **FR-DAY-2.** The card of the day does not change until the next local day, including across time-zone travel within that day. The next local day begins once the card's own date has ended both where it was drawn and where the wearer is. The journal is the only record of the card ([ADR-0032](adr/0032-the-journal-is-the-only-record-of-the-card-of-the-day.md)).
- **FR-DAY-3.** Before it is drawn, surfaces that show it invite the wearer to draw. Nothing is drawn without the wearer asking.
- **FR-DAY-4.** The card of the day carries a moon-phase stamp: the name and symbol of the moon's phase on the day it was drawn. Ordinary draws carry none (ADR-0002).
- **FR-DAY-5.** The phase is computed on the watch from the date alone, by a pure function in `TarotCore`. It names one of the eight phases and agrees with a published almanac to within a day. Its tests use a table of known dates.

### 7.6 System surfaces

- **FR-SYS-1.** A **Draw a card** App Intent draws, saves, and answers with the card's name and meaning without opening the app. It uses the same draw service as the interface and adds no artificial delay. It runs in the app's process without a scene, and an open Journal then lists the card while Draw stays as it was ([ADR-0029](adr/0029-the-draw-intent-runs-in-the-app-process-on-the-root-the-app-registers.md)). The card is named as VoiceOver names it (8.5). A card that could not be saved, a journal that could not be opened, or a deck that could not be loaded is said in the answer.
- **FR-SYS-2.** A **Look up a card** App Intent takes a card and answers with its upright meaning in the active deck. It draws nothing, saves nothing, and changes no screen. Card entities carry text only, never image data; watchOS 27 limits an app's entities to 10 MB in total. An entity is a card's position and name, so a card saved in a shortcut stays valid in every deck ([ADR-0031](adr/0031-a-card-entity-is-a-position-and-a-name-and-the-app-target-holds-the-app-shortcuts.md)). A card this version does not know, or a deck that could not be opened, is said in the answer.
- **FR-SYS-3.** App Shortcuts expose both intents to Siri and the Shortcuts app with spoken phrases, each of which holds the app's name. A phrase may name a card of the active deck ([ADR-0031](adr/0031-a-card-entity-is-a-position-and-a-name-and-the-app-target-holds-the-app-shortcuts.md)).
- **FR-SYS-4.** Complications and a Smart Stack widget show the card of the day in the circular, corner, inline, and rectangular accessory families. The rectangular family also shows the moon-phase stamp. Before the draw every family invites the wearer to draw; if the journal cannot be read, the widget says neither. Tapping opens that card, or Draw when there is none, and never draws ([ADR-0002](adr/0002-card-of-the-day-with-moon-phase.md), [ADR-0033](adr/0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md)).
- **FR-SYS-5.** A control draws a card. Controls are available to watch apps from watchOS 26.0, in Control Center, the Smart Stack, and the Action button on Apple Watch Ultra. A press opens the app on Draw and asks for the draw the orb asks for, an ordinary card and never the card of the day. A press while a draw runs or its card is on its way is ignored (FR-DRAW-7), and one while a note is being written is dropped, so the note stays. Nothing is drawn or saved in the widget extension ([ADR-0034](adr/0034-the-draw-control-opens-the-app-and-asks-draw-to-draw.md)).

## 8. Content and data

### 8.1 Card identity

Every deck in version 1 has the same 78 positions. A position has a stable identifier that never changes and is the same in every deck:

```text
major.00 … major.21
wands.01 … wands.14      (11 page, 12 knight, 13 queen, 14 king)
cups.01 … cups.14
swords.01 … swords.14
pentacles.01 … pentacles.14
```

The identifier names a position, not the number printed on a card. A deck gives each position its own title, numeral, place in the running order, art, and text. The Tarot de Marseille shows why this matters: it calls `major.00` "Le Mat" and leaves it unnumbered, prints no title on Death, names its suits Bâtons, Coupes, Épées, and Deniers, and numbers Justice VIII and Strength XI, the reverse of the Waite–Smith order. So `major.08` always means Strength; the Marseille manifest titles it "La Force", numbers it XI, and sorts it eleventh. Journal entries, intents, and search all key on the position identifier.

### 8.2 Card content

For each position: title, upright meaning, reversed meaning, three to six keywords for each orientation, and a one-line summary for small surfaces. The text is drafted for this project (ADR-0004). The owner approved the Major Arcana's; later text ships without the owner's review, once a reviewer who did not draft it has checked it ([ADR-0038](adr/0038-later-card-text-ships-without-the-owners-review.md)).

Content lives in two layers. A **base text** covers all 78 positions. A deck's manifest may override any field for any card. A deck with no overrides inherits everything, so a new art-only deck needs no writing. The base text is one JSON file, `{ "schemaVersion": 1, "cards": { "major.00": { … }, … } }`, whose entries each hold `title`, `upright`, `reversed`, `uprightKeywords`, `reversedKeywords`, and `summary`, the names a deck override uses. The Tarot de Marseille overrides a good deal: French titles, its own numbering, and the meanings of its pip and court cards, which that tradition reads differently (ADR-0007).

### 8.3 Deck packs

A deck is a directory, the same whether it ships in the app or arrives later. Nothing in the app assumes a deck came from the bundle.

```text
Decks/waite-smith-1909/
├── deck.json
├── cards/major.00.heic … pentacles.14.heic     78 images
└── thumbs/major.00.heic … pentacles.14.heic    78 thumbnails
```

```json
{
  "schemaVersion": 1,
  "id": "waite-smith-1909",
  "name": "Roses & Lilies Tarot (1909)",
  "structure": "tarot78",
  "access": { "kind": "free" },
  "aspectRatio": [11, 19],
  "theme": { "accent": "#C9A227", "gradient": ["#1B1030", "#2A1B5E", "#3B2A7A"] },
  "groups": { "major": "Major Arcana", "wands": "Wands", "cups": "Cups", "swords": "Swords", "pentacles": "Pentacles" },
  "previewCards": ["major.00", "major.01", "major.17", "cups.01"],
  "provenance": {
    "work": "Tarot illustrated by Pamela Colman Smith for A. E. Waite, first published in London in 1909.",
    "source": "Which printing was scanned, who scanned it, and a link.",
    "rights": "Why this printing and these scans may be sold."
  },
  "cards": {
    "major.00": { "title": "The Fool" }
  }
}
```

A premium deck differs in `"access": { "kind": "premium", "productID": "…" }`. A card's numeral and place in the running order follow the standard order unless the deck says otherwise; the Marseille manifest has `"major.08": { "title": "La Force", "numeral": "XI", "order": 11 }`. In the standard order the Major Arcana carry Roman numerals, with 0 for the Fool, and minor cards carry no numeral: they show their title only. Each card's place in its group's order is its position's number.

`cards` holds overrides only, and may be left out. An override may hold `title`, `numeral`, `order`, `upright`, `reversed`, `uprightKeywords`, `reversedKeywords`, and `summary`. A field left out is inherited. `"numeral": null` leaves a card unnumbered (the Marseille Fool), and `"title": null` marks it intentionally untitled (the Marseille Death); no other field may be `null`. A key the contract does not define is an error, so a misspelt field cannot be silently ignored.

- **DATA-1.** Art is committed to the repository with its deck. A clean clone builds the shipping app.
- **DATA-2.** Images are HEIC at one resolution sized for the largest supported display. Budgets, to confirm with real art in Epic 2: card images average at most 60 KB, thumbnails average at most 6 KB, a whole deck at most 5.2 MB.
  - **The largest display** is 422 × 514 pixels, on Apple Watch Ultra 3 and Ultra 4 (49mm); Series 12 (46mm) is 416 × 496 (Appendix B).
  - **The display assumption.** A card is shown aspect-fit to the display's height, and a thumbnail aspect-fit within an 88-pixel list row; `build` sizes the images for exactly that.
  - **Sizes.** A card image is the smallest exact multiple of the deck's `aspectRatio`, reduced to lowest terms, that fills the largest display along its binding side: for 11:19, height binds and 19 × 28 = 532 ≥ 514, so a card is **308 × 532**. A thumbnail is the smallest exact multiple that fills an 88-pixel square, a 44 pt list row at @2x: for 11:19, **55 × 95**. `build` never enlarges a scan.
  - **Encoding.** 8-bit 4:2:0 HEIC at a fixed quality, in sRGB, with no alpha and no metadata. Transparent pixels are flattened onto white, the colour of card stock; 16-bit gray scans are scaled to 8 bits; 32-bit integer and floating-point scans are refused ([ADR-0015](adr/0015-encode-deck-images-with-pinned-pillow-heif.md)).
  - **Units and measures.** Decimal bytes: 1 KB is 1 000 bytes and 1 MB is 1 000 000, as in NFR-4. The card and thumbnail budgets are averages over a pack's 78 images, not per-image maxima. The deck budget is the apparent size of every file in the pack, `deck.json` included.
  - **The deck budget fits the averages.** 78 × (60 + 6) KB is 5.148 MB, so the owner set the deck budget at 5.2 MB (ruling on #21, 2026-12-03): a deck at both averages, with its `deck.json`, fits. Epic 2 (#25) confirms the numbers with the real art.
  - The `deck-budget` pre-commit hook (`scripts/deck budget --all`) checks every committed pack against these budgets, so CI enforces them.
- **DATA-3.** Views decode images at display size and off the main actor. `DeckLibrary` only finds an image's file; the decoder is built with its first consumer, the card view in `DesignSystem` (#27).
- **DATA-6.** Every manifest records the deck's provenance: the work, the exact source of the scans, and the basis on which they may be sold. Only public-domain art ships (ADR-0005, ADR-0007).

### 8.4 The deck tool

A small, typed Python command-line tool under `scripts/` prepares decks. Python is used because the work is image and JSON processing, and the repository's Python standards already apply.

- **TOOL-1.** `validate` checks a deck pack against the JSON Schema and the rules in 8.5.
- **TOOL-2.** `build SCANS PACK` turns source scans, one `<position>.<png|jpg|jpeg|tif|tiff>` per position, into card images and thumbnails at the DATA-2 sizes, and reports each deck's total. It crops each scan to the manifest's `aspectRatio` around its centre, converts it to sRGB, and replaces the pack's images only when every budget holds, so a failed build leaves the pack unchanged. `budget` measures packs against DATA-2 without changing them. Both accept `--json`.
- **TOOL-3.** The JSON Schema, `schemas/deck.schema.json`, is the contract for a manifest's structure. The pre-commit hook validates every `deck.json` against it, and the Swift decoder has tests against the same fixtures: the fixture packs under `Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures/`, one valid pack and one `invalid-*` pack per failure, which the deck tool's tests use too.

### 8.5 Validation

A deck that breaks any rule fails `validate`, fails CI, and is rejected by the app at load time with a typed error. Decoding rejects a manifest that breaks the schema; validation then reports every rule the pack breaks, not only the first. Text is read scalar by scalar, the same way in the app and the deck tool within the Unicode version both share: text is blank when every scalar has Unicode's White_Space property, a keyword's words are its runs of scalars without it, and two keywords repeat when their words match after each scalar is lowercased by its full context-free Unicode mapping and the result is put in NFC ([docs/linting.md, "Deck packs"](linting.md#deck-packs)).

- Exactly 78 cards, one for each position identifier: the base text has an entry for every position, and `cards` and `previewCards` name only positions.
- Every card image and thumbnail exists, `cards/<position>.heic` and `thumbs/<position>.heic`; no orphan files, so the pack holds nothing else but `deck.json`.
- Every card resolves to non-empty meanings and three to six keywords for each orientation after layering, and to a non-empty title unless the deck marks the card intentionally untitled with `"title": null`. An untitled card shows its number and art with no title, and VoiceOver reads the position's name.
- Keywords are short (one to three words) and unique within a card, across both orientations, ignoring case and spacing.
- Preview cards exist: at least one, each a position, none named twice. A premium deck has a non-blank product identifier, and a free deck has none.
- The provenance record is present and every field is filled in.
- The theme's accent reaches a WCAG 2 contrast ratio of 3:1 against each stop of its gradient. Text tokens are not involved; text contrast is A11Y-3's ([ADR-0014](adr/0014-check-the-deck-accent-against-its-gradient-in-tarotcore.md)).

### 8.6 The journal

One SwiftData model, versioned from the first release.

| Field | Notes |
| --- | --- |
| `id` | UUID |
| `drawnAt` | instant of the draw |
| `timeZoneID` | zone at the time of the draw, so grouping by day stays correct after travel |
| `deckID`, `cardID` | references, for art and for navigating to the card |
| `orientation` | upright or reversed |
| `deckName`, `cardTitle`, `meaning` | snapshot at draw time (FR-JRN-10) |
| `kind` | ordinary draw or card of the day |
| `note` | optional, at most 500 characters |

The journal lists entries oldest first by `drawnAt`, and entries drawn at the same instant by `id`; the Journal area reads them newest first, a page at a time, in exactly the reverse of that order (FR-JRN-2). The orientation and kind are stored as fixed names, never a Swift encoding ([ADR-0024](adr/0024-the-journal-and-settings-live-in-the-app-group.md)).

The store cleans every note it saves with TarotCore's `NoteSanitizer`, so the 500-character rule of FR-JRN-4 holds for every caller, and a note that is empty once cleaned is no note. Beside `append`, the store sets a note on an entry it holds, deletes the entries with given ids or all of them, counts them, reads the id of every one, reads only the entries with given ids, and reads the cards of the day drawn in a range of dates ([ADR-0026](adr/0026-draw-edits-notes-through-the-journal-editor-appshell-hands-in.md)). Each write is one save, and a write that fails leaves the journal as it was.

- **DATA-4.** The schema is a `VersionedSchema` with a `SchemaMigrationPlan` from version 1, and every later change ships with a migration and a migration test. Each released version leaves a store file it wrote among the tests' fixtures, which every later version must open; [docs/journal-migrations.md](journal-migrations.md) is the template.
- **DATA-5.** Settings (active deck, reversals, quick reveal, recently viewed cards, the lost decks the wearer was told of) are small values in the App Group's defaults, behind a typed wrapper. Before #37 they were in the standard defaults ([ADR-0020](adr/0020-settings-live-in-their-own-module.md)); on its first launch after #37 the app copies each setting, list and choice from there into the App Group's defaults, once, and after that reads only the App Group's, unless the App Group's defaults cannot be opened, when it falls back to the standard defaults for that launch rather than lose the settings ([ADR-0024](adr/0024-the-journal-and-settings-live-in-the-app-group.md)). The active deck is a deck's identifier, unset until the wearer chooses one ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)).

## 9. Architecture

### 9.1 Shape

A thin app target over a local Swift package. The Xcode project is generated from `App/project.yml` by a pinned XcodeGen and committed (ADR-0010). Logic lives in the package, where it builds and tests without a simulator; the app target holds the entry point, the asset catalog, and configuration.

```text
App/
├── ChronoTarot.xcodeproj
├── ChronoTarot Watch App/      @main, Info.plist, assets
├── ChronoTarot Widgets/        widget extension
├── ChronoTarotUITests/         XCUITest smoke tests
├── StoreKitTests/              tests of StoreKit and of purchases over it (ADR-0036)
├── StoreTestHost/              the empty watch app they run in, never shipped
├── Products.storekit           the StoreKit configuration (IAP-9)
└── (iOS container target: no sources)
Packages/ChronoTarotKit/
├── Sources/<Module>/
└── Tests/<Module>Tests/
Decks/                          deck packs (8.3)
DevelopmentDecks/               the placeholder packs Debug builds bundle (ADR-0016, ADR-0030)
schemas/                        JSON Schemas for deck files (8.4)
```

### 9.2 Modules

| Module | Owns | May import |
| --- | --- | --- |
| `TarotCore` | Card positions, decks, orientation, the draw engine, manifest decoding and validation. Pure Swift | Foundation |
| `DeckLibrary` | Finding deck packs, the catalog, the active deck, image lookup. It decides which deck is active, from the wearer's stored choice and what they own ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)), and names the art of a locked deck's preview cards alone ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)) | `TarotCore`, `DeckStore`, `Settings` |
| `Journal` | The SwiftData schema, migrations, the journal store, and the read-only reader the widget uses ([ADR-0033](adr/0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md)) | `TarotCore`, SwiftData |
| `DeckStore` | Products and entitlements: `EntitlementProvider`, `DeckSelling` (prices, purchases and restoring them, [ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)), the provider that holds every rule about a purchase, the `DeckStorefront` it asks, which AppShell implements over StoreKit ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)), and the Debug-only fake | `TarotCore`, StoreKit |
| `Settings` | The settings store: the small values kept between launches (DATA-5), such as reversals and quick reveal ([ADR-0020](adr/0020-settings-live-in-their-own-module.md)), and the lists beside them, such as recently viewed cards ([ADR-0022](adr/0022-list-settings-sit-beside-the-bool-settings.md)), and the single choices, such as the active deck ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)) | Foundation |
| `DrawService` | Draw, then save: the one path used by the interface, intents, and widgets. It reads reversals from `Settings` on every draw | `TarotCore`, `DeckLibrary`, `Journal`, `Settings` |
| `DesignSystem` | Tokens, glass components, the card view and its image decoder (DATA-3), motion, haptics | SwiftUI, ImageIO |
| `DrawFeature`, `ReferenceFeature`, `JournalFeature`, `DecksFeature` | One area each: views and an `@Observable` model | `TarotCore`, `DesignSystem`, service protocols, such as DeckLibrary's read-only `DeckBrowsing` for Reference ([ADR-0021](adr/0021-reference-reads-decks-through-deck-browsing.md)), `DeckLookup` for the Journal ([ADR-0025](adr/0025-journal-reads-decks-through-deck-lookup.md)), and `DeckChoosing` for Decks ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)) with `DeckCrediting` for About (REL-6), which buys through DeckStore's `DeckSelling` ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)). Draw presents the Journal's note editor, which AppShell hands in ([ADR-0026](adr/0026-draw-edits-notes-through-the-journal-editor-appshell-hands-in.md)) |
| `AppShell` | Root navigation, the composition root, `Live/` implementations, and the App Intents (`Intents/`); their App Shortcuts are in the app target (ADR-0031) | everything |
| `Widgets` | The widget extension's timeline, entries, views and configuration, and the draw control's intent and label ([ADR-0034](adr/0034-the-draw-control-opens-the-app-and-asks-draw-to-draw.md)). The extension links it alone ([ADR-0028](adr/0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md)). It reads the journal and cannot write it ([ADR-0033](adr/0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md)) | `TarotCore`, `Journal`, `DesignSystem`, WidgetKit |
| `TestSupport` | The doubles the test targets share, such as the seeded generator, the immediate and recording clocks, and the fixture and counting deck sources. Linked by test targets only, never by the app ([ADR-0012](adr/0012-features-save-through-journal-and-tests-share-a-support-target.md)) | `TarotCore`, `DeckStore`, `Settings`, `DeckLibrary`, `Journal` |

- **ARCH-1.** Features never import each other. `AppShell` connects them.
- **ARCH-2.** Features depend on protocols for services, never on SwiftData or StoreKit types.
- **ARCH-3.** `TarotCore` imports nothing but Foundation, so its tests run on Linux in seconds.
- **ARCH-4.** No third-party packages.

### 9.3 Composition and dependencies

- **ARCH-5.** Every long-lived object is created once, in the composition root in `AppShell`, and passed in. No singletons, and no default arguments that construct dependencies.
- **ARCH-6.** The only code that reads the real clock, calendar, or random source is under `Live/`. Everything else receives them.

| Injected | In the app | In tests |
| --- | --- | --- |
| `any RandomNumberGenerator` | `SystemRandomNumberGenerator` | a seeded generator |
| `any Clock<Duration>` | `ContinuousClock` | a clock that advances instantly (`ImmediateClock`), or one that also records each wait (`RecordingClock`) |
| `now` and `Calendar` | the system's | fixed values |
| `DeckLibrary` | deck packs in the bundle | fixture packs |
| `JournalStore` | SwiftData on disk, in the App Group | SwiftData in memory for the journal's own tests and the composition root; `InMemoryJournalStore` for the rest |
| the time zone | the system's, read on every draw | a fixed zone |
| `SettingsStore`, `ListSettingsStore` | the App Group's `UserDefaults` (ADR-0020, ADR-0022, ADR-0024) | `InMemorySettingsStore` |
| `EntitlementProvider` | `StoreKitEntitlementProvider` over StoreKit | the same over a scripted store; or a fake, which Debug builds use too |

### 9.4 Concurrency and errors

- **ARCH-7.** Swift 6 language mode with complete concurrency checking. Views and their models are main-actor isolated; stores are actors or `Sendable` values. No unchecked sendability.
- **ARCH-8.** Structured concurrency only. Work started by a view is cancelled when the view goes away.
- **ARCH-9.** Each module defines a typed error. Errors propagate to the feature model, which turns them into a state the view shows. Nothing is swallowed, and the app never crashes on a recoverable failure.
- **ARCH-10.** Logging uses `os.Logger`, one category per module. Note text and anything else the wearer wrote is logged as private.

### 9.5 State and navigation

- **ARCH-11.** Each feature has one `@Observable` model that holds its navigation state as a value (a path or an optional destination). Sheets and pushes derive from that value, so a dismissal always updates it.
- **ARCH-12.** Views contain layout and bindings only. Decisions live in the model, where they are unit-tested.

## 10. Premium decks

### 10.1 Principle

Adding a deck to sell is a content change: a deck pack, a product in App Store Connect, and an entry in the StoreKit configuration file. No Swift changes.

### 10.2 Entitlements

- **IAP-1.** Each premium deck is one non-consumable product (a default; see section 15). Its product identifier is in the deck's manifest.
- **IAP-2.** `EntitlementProvider` answers one question: which deck identifiers does this wearer own? The live implementation reads `Transaction.currentEntitlements`, and deals with what is in `Transaction.unfinished` at launch and with each of `Transaction.updates`. A check that was cut short is no answer: the last whole one stands, or the provider says it does not know, and the stored choice is left alone ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)). The provider also has a stream that says its answer may have changed, on which the app asks again ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)).
- **IAP-3.** An owned deck should open with no connection. StoreKit keeps the wearer's transactions on the watch. The app asks it each time a deck that is sold is concerned, never for the free deck alone, and stores no copy of its own ([ADR-0039](adr/0039-storekits-record-on-the-watch-is-the-ownership-cache.md)). That it answers offline is not confirmed: Apple does not state it, so a person checks it on a watch in Airplane Mode, and nothing is released until that passes ([release checklist](release-checklist.md)).
- **IAP-4.** A refund or revocation locks the deck again. Journal entries drawn from it remain readable (FR-JRN-10). If the locked deck was active, the free deck becomes active and the wearer is told, once for each loss, in an alert that waits until no card is turning and nothing is open over the page. It says that the deck is no longer available, not why, because the app cannot tell a refund from another Apple Account ([ADR-0039](adr/0039-storekits-record-on-the-watch-is-the-ownership-cache.md)).
- **IAP-5.** Restore Purchases is in Settings and on every locked deck's page in Decks. It asks the App Store again for everything the wearer bought, which may ask for their password, so it runs only when they tap it. What they own afterwards decides what they are told, not how the call ended. A restore that fails or is cancelled changes nothing itself: what the App Store lists afterwards stands, as after any check. One restore or purchase runs at a time ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)).
- **IAP-6.** Pending purchases (Ask to Buy), cancellations, and failures each have a clear state. Buying while offline says a connection is needed. A purchase whose signature does not hold unlocks nothing and says so. The store never reports a declined request, so "Waiting for approval" ends when the deck is owned or Settings is opened again ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)).
- **IAP-7.** The free deck is fully usable for ever. Nothing in Draw, Reference, or the Journal is paywalled.

### 10.3 Delivery

Decided (ADR-0006): **every deck ships inside the app, and a purchase unlocks it.** This keeps the offline promise absolute and needs no server.

Why not download on purchase: Apple's hosted asset delivery does not cover watchOS. Background Assets lists no watchOS support, and on-demand resources are deprecated in watchOS 27 with no watchOS replacement named. Downloading would mean running a file host and writing resumable, verified downloads on a watch.

The cost is size: decks share the 75 MB ceiling. At 5.2 MB a deck, that is room for roughly ten.

The seam that keeps the other door open: decks are read through a `DeckSource`. Version 1 has one implementation that reads the bundle. A downloaded-deck source could be added later without touching features.

- **IAP-8.** A locked deck's art is in the bundle but is never shown beyond its preview cards. Only owned decks can be made active. `DeckLibrary` keeps both rules, so no screen has to ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)).

### 10.4 Testing

- **IAP-9.** A StoreKit configuration file in the repository defines every product, so purchase flows run in the simulator and in tests with no App Store Connect account. The file is `App/Products.storekit`, and `scripts/xcodeproj/check.py` fails unless it sells exactly the products the premium packs' manifests name. It is a resource of the StoreKit tests alone, and the archive guard fails an archive that holds a `.storekit` file ([ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)). A Debug build buys from a fake store unless it is launched with `-ChronoTarotUITestStoreKit` (QE-8).
- **IAP-10.** StoreKit tests cover purchase, cancel, pending, failure, no connection, an unverified purchase, one left unfinished, refund, and restore, over the app's own provider ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)). They cannot show that a restore fetches a purchase, because the test store lists every purchase without one. They run in `StoreTestHost`, an empty watch app, because StoreKit's test store does not work in the app itself, and on the watchOS 26 leg only, because it does not work on the watchOS 27 simulators. So no automated test covers real StoreKit on watchOS 27: a person buys a deck in the sandbox on a watch before each release ([release checklist](release-checklist.md), [ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md), [#253](https://github.com/Geoffe-Ga/chrono-tarot/issues/253)).
- **IAP-11.** A premium test deck exercises the whole path in tests and in the sandbox. It is never part of a release build: it is generated, sits in `DevelopmentDecks/` beside the development pack, and the archive guard fails a Release that holds it, wherever it is put, or that names the fake entitlements ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)).

### 10.5 Launch catalog

- **IAP-12.** Version 1.0 ships two decks: Roses & Lilies Tarot (1909), the Waite–Smith deck in its first printing, free and active by default, and a Tarot de Marseille, for sale (ADR-0007, ADR-0042).
- **IAP-13.** Only public-domain art ships, and each deck's manifest records the evidence (DATA-6). The Thoth deck was asked for and is left out because its paintings are still in copyright. A licensed or revenue-share deck can be added later as content; nothing in the architecture changes.

## 11. Randomness

- **RNG-1.** In the app, the only source of randomness is `SystemRandomNumberGenerator`, the operating system's cryptographically secure generator.
- **RNG-2.** A card is chosen with the standard library's uniform selection (`Int.random(in:using:)` or `shuffled(using:)`), which is unbiased. No modulo arithmetic on random values.
- **RNG-3.** Orientation is an independent fair choice (`Bool.random(using:)`), made only when reversals are on.
- **RNG-4.** Each draw is independent of every earlier draw. There is no no-repeat memory, so the same card can come up twice in a row, as it can with a reshuffled physical deck (ADR-0003).
- **RNG-5.** A draw of several cards (a future spread) shuffles the whole deck and takes from the top, so one draw never repeats a card.
- **RNG-6.** Nothing seeds, stores, or logs generator state. The time is never an input.
- **RNG-7.** The engine takes the generator as a parameter. The lint rule `no_insecure_random` rejects any call that omits it.

Tests use a deterministic generator and assert exact outcomes. The fairness test is a chi-square test over seeded draws: a fixed seed and a fixed number of draws (1,000 per card), with the statistic required to stay under the 99.9th percentile of the chi-square distribution with 77 degrees of freedom. The seed and the count are fixed, so the statistic is one number that cannot change from run to run, and the test cannot flake. It shows the engine spreads draws evenly over the 78 cards. It cannot detect modulo bias: with a 64-bit generator, `next() % 78` favours some cards by about 78 in 2^64, far below anything a sample can show. RNG-2 is therefore enforced by review and the `no_insecure_random` lint rule, not by this test. The lint rule rejects a random call that does not take the injected generator; it does not see `%`, so modulo arithmetic is caught in review. There are no statistical tests on real randomness: a test that can fail by chance is a flaky test.

## 12. Quality engineering

### 12.1 The gate

`scripts/check-all.sh` is the single gate, run by the pre-push hook and by CI. It runs the static checks everywhere and, on a Mac, the package tests and the watch app's tests on watchOS 26 and 27 ([`docs/linting.md`](linting.md#tests-in-the-gate-and-in-ci)). On Linux it runs the static checks only and says so.

### 12.2 Compiler

- **QE-1.** Swift 6 language mode in every target: `SWIFT_VERSION = 6` for the app's targets and `swiftLanguageModes: [.v6]` for the package's.
- **QE-2.** Warnings are errors, in Swift and in the asset and string catalogs. Swift has a setting for it (`SWIFT_TREAT_WARNINGS_AS_ERRORS`, and `.treatAllWarnings(as: .error)` in the package). The asset catalog and String Catalog compilers have none: Xcode 26.3's build specifications offer only switches that turn their warnings on or off. So `scripts/strict-build.sh` builds everything from clean and fails if the build reports a warning from any tool, catalogs included. On Xcode 26.3 a missing image in an asset catalog fails it this way. Malformed String Catalogs produced no warning to test against. Nor does the compiler warn of words written in a view and missing from every catalog, so the package's tests hold the code to the catalogs instead (NFR-7, [`docs/linting.md`](linting.md#words-outside-a-string-catalog)).
- **QE-3.** The stricter upcoming features are on: explicit `any` for existentials, internal imports by default, and member import visibility. The settings are `SWIFT_UPCOMING_FEATURE_EXISTENTIAL_ANY`, `SWIFT_UPCOMING_FEATURE_INTERNAL_IMPORTS_BY_DEFAULT` and `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY` in the xcconfig, and `.enableUpcomingFeature` with `ExistentialAny`, `InternalImportsByDefault` and `MemberImportVisibility` in the package. Swift 6 mode does not turn them on by itself. #15 proved each one active with a violating line that failed the build, and `scripts/strict-build.sh` confirms the names on every CI run on Xcode 27: it fails unless every Swift module was compiled with the matching flags.
- **QE-4.** Settings live in shared `.xcconfig` files and the package manifest, not in the project file. One exception: the StoreKit tests pass one fixed Swift flag, because a header in Apple's StoreKitTest uses a type Apple has deprecated. `scripts/xcodeproj/check.py` allows that value on that target only ([ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)).
- **QE-5.** `swiftlint analyze` runs in the "Strict build (watchOS 27)" job for unused imports and declarations, on the compiler log of `scripts/strict-build.sh`'s clean build, and fails unless it analyzed every Swift file.

### 12.3 Tests

| Layer | What | Where it runs | Line coverage |
| --- | --- | --- | --- |
| Domain | `TarotCore`: engine, validation, decoding | `swift test` on Linux and macOS | 100% |
| Services | `DeckLibrary`, `Journal`, `DeckStore`, `Settings`, `DrawService` | `swift test` on macOS | at least 95% |
| Feature models | every `@Observable` model, and `Widgets`, the widget's timeline and views ([ADR-0028](adr/0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md)) | `swift test` on macOS | at least 95% |
| Test support | `TestSupport`: the doubles the test targets share, such as the seeded generator ([ADR-0012](adr/0012-features-save-through-journal-and-tests-share-a-support-target.md)) | `swift test` on macOS | 100% |
| Views | previews compile; no logic to cover | build | not measured |
| App | launch, one draw, one lookup, one journal edit, one purchase | XCUITest on the watch simulator | not measured |
| StoreKit | what StoreKit itself does in the cases purchases rely on, and the app's purchases over it | `StoreKitTests`, hosted in `StoreTestHost` on the watchOS 26 simulator only ([ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)) | not measured |

- **QE-6.** Unit tests use Swift Testing. Suites are structs, names are sentences, and a missing value fails through `#require`, not a force unwrap.
- **QE-7.** Tests are deterministic: seeded randomness, an instant clock, a fixed date and calendar, an in-memory store. No sleeps and no dependence on test order. A test waits for another task only through `TestSupport`'s `waitUntil`, `Gate` and `Call`, in a suite with a time limit, so a wait that is never met fails its test instead of hanging the run (#228). The limit is five minutes: it ends a hang and measures nothing, so a slow machine must not reach it; `WaitingRuleTests` checks both.
- **QE-8.** UI tests are few. Launch arguments select the in-memory store and reduced motion, never a seed: the app ships no seed hook (RNG-1, RNG-6), so a UI test reads the card it drew instead of fixing it. Each UI test also pins every setting it does not test off with `-<key> NO`, and every list setting empty, and the active deck unset, with `-<key> ()`, which `UserDefaults` reads ahead of anything stored, so no setting left on the simulator leaks into a run (ADR-0020, ADR-0022, ADR-0030). Eight more arguments exist in Debug builds only: `-ChronoTarotUITestFailFirstDeckLoad` makes the deck source fail its first read, so a UI test can drive the deck-failure screen and its Retry (FR-DRAW-8); `-ChronoTarotUITestHoldReveal` lets the orb's morph run and holds the card's turn until it is skipped, so a UI test can tap the card while it is still turning over (UX-1); `-ChronoTarotUITestInMemoryJournal` keeps the journal in memory for the launch, so a UI test counts only its own draws (ADR-0024); `-ChronoTarotUITestReversedJournalEntry` does the same and opens that journal already holding one card drawn upright and then reversed, fixed in every field, so a UI test checks how the Journal shows a reversed entry without a seed; `-ChronoTarotUITestReduceMotion` turns Reduce Motion on below the app's root, through the environment every feature reads, so a UI test runs the cross-fades (UX-2) whatever the simulator's setting; `-ChronoTarotUITestOpenOn`, followed by `reference`, `draw` or `journal`, opens the app on that page, so a UI test of a page does not depend on a swipe it does not test (#217); `-ChronoTarotUITestOwnPremiumTestDeck` makes the wearer own the premium test deck, so a UI test can choose it with no purchase (IAP-11); and `-ChronoTarotUITestStoreKit` has the app buy from StoreKit in place of the fake store, for a run by hand and never for a UI test, since what is bought outlives the launch ([ADR-0037](adr/0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md)). A reversed card on Draw is never fixed for a UI test: one launched with reversals on checks, whichever way up the card comes, that Draw and the Journal show the "Reversed" caption exactly when it reads reversed and that the Journal reads it as Draw did, and the package's seeded tests prove a draw with reversals on does come up reversed. All eight are compiled out of Release with `#if DEBUG`, and the archive guard fails a Release archive whose watch app contains any argument's text. The App Group's defaults read the pins ahead of what they store, as the standard defaults do. A UI test that fails intermittently is fixed or deleted, never retried.
- **QE-9.** Coverage thresholds are enforced per module in CI and are never lowered to merge. `scripts/test-package.sh` enforces them through `scripts/ci/coverage_gate.py`, which counts lines by source path (`Sources/<Module>/`). A module with a threshold that is missing from the report or has no executable lines fails, and so does a report with no file under `Sources`, which is what a path mismatch looks like. Every module `Package.swift` declares must have a threshold or be listed as unmeasured (`AppShell`, `DesignSystem`), and on macOS every thresholded module must be declared, so a new, renamed or removed module cannot go unmeasured. Each feature module is measured as a whole, its SwiftUI views included (owner, 2026-12-29, #76).
- **QE-10.** Mutation testing on `TarotCore` runs before each release, aiming for at least 80% of mutants killed. It is not a merge gate. `scripts/mutation-test.sh` runs it, and [`mutation-testing.md`](mutation-testing.md) holds the last score and every surviving mutant with its verdict.

### 12.4 Continuous integration

| Job | Runner | Does |
| --- | --- | --- |
| Static (exists) | `ubuntu-latest` | `scripts/check-all.sh` |
| Domain tests | `ubuntu-latest`, pinned Swift image | `swift test` for `TarotCore` |
| Strict build (watchOS 27) | `xcode-27` (GitHub's macOS 27 image: Xcode 27.1 by default, watchOS 27 simulators), with Xcode 27.2 pinned through `DEVELOPER_DIR` | the project check; the strict build of the watch scheme and the StoreKit tests; `swiftlint analyze` ([ADR-0041](adr/0041-split-the-strict-build-by-platform-and-analyze-by-rule.md)) |
| Package tests and strict build (macOS) | `xcode-27`, Xcode 27.2 pinned | package tests on the Mac host, the coverage thresholds' source; coverage thresholds; the strict build of the package for macOS ([ADR-0041](adr/0041-split-the-strict-build-by-platform-and-analyze-by-rule.md)) |
| Build for testing (watchOS 27) | `xcode-27`, Xcode 27.2 pinned | `xcodebuild build-for-testing` of the watch app and its UI test with the watchOS 27 SDK for any watchOS simulator; hands the test products to the next job ([ADR-0023](adr/0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md)) |
| Test (watchOS 27) | `xcode-27`, Xcode 27.2 pinned | builds every package test target with Xcode 27.2 from the package's own scheme and runs them, then runs the UI tests from those products with `xcodebuild test-without-building`, on a watchOS 27 simulator ("Apple Watch Series 12 (46mm)") ([ADR-0023](adr/0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md)) |
| Build for testing (watchOS 26) | `xcode-27`, Xcode 27.2 pinned | `xcodebuild build-for-testing` of the watch app and its UI test with the watchOS 27 SDK for any watchOS simulator; hands the test products to the next job ([ADR-0013](adr/0013-test-watchos-26-on-the-macos-26-image.md)) |
| Test (watchOS 26) | `macos-26` (preinstalled watchOS 26 simulators), Xcode 26.6 pinned | builds every package test target with Xcode 26.6 and the watchOS 26 SDK from the package's own scheme and runs them, builds and runs the StoreKit tests, then runs the UI test from those products with `xcodebuild test-without-building`, on a watchOS 26 simulator ("Apple Watch Series 11 (46mm)", runtime 26.2 (23S303), preinstalled on the image and pinned in `scripts/tools/versions.env`; no fallback to another 26.x) ([ADR-0013](adr/0013-test-watchos-26-on-the-macos-26-image.md), [ADR-0017](adr/0017-build-the-watchos-26-unit-tests-with-xcode-26.md)) |
| Archive guard | `xcode-27` | archives the container scheme unsigned and checks that the watch app is embedded, embeds the widget extension, names no networking framework or class, holds no `.storekit` file, and is under the size budget |

- **QE-11.** No job retries, sleeps, or continues on error.
- **QE-12.** The runner label and simulator names were confirmed against GitHub's runner-images README and the `xcode-27` image readme (image 20261123.0387.2) when #14 added the macOS jobs. That image ships watchOS 27 simulators only, and a watchOS 26 runtime downloaded onto it was ejected mid-test by the image (#88), so the watchOS 26 leg is built there and tested on `macos-26`, whose watchOS 26 simulators are preinstalled ([ADR-0013](adr/0013-test-watchos-26-on-the-macos-26-image.md), superseding [ADR-0011](adr/0011-download-the-watchos-26-runtime-in-ci.md)). Xcode 26.6 there cannot load Swift Testing bundles Xcode 27.2 built (run 47188078760), so the package's unit tests for watchOS 26 are built on `macos-26` with Xcode 26.6 and the watchOS 26 SDK; package code must therefore compile with both toolchains ([ADR-0017](adr/0017-build-the-watchos-26-unit-tests-with-xcode-26.md)).

### 12.5 Other requirements

- **NFR-1.** Launch to an interactive Draw area within one second on the slowest supported watch: Series 6 on watchOS 26, and Series 9 or Ultra 2 on watchOS 27 (Appendix B). [docs/performance.md](performance.md) says how NFR-1 to NFR-3 are measured on a watch, and holds the results. None has been measured yet.
- **NFR-2.** Choosing a card takes under 10 ms, not counting the reveal.
- **NFR-3.** Animations hold the display's frame rate. Lists never decode a full-size image.
- **NFR-4.** The watch app is at most 60 MB, leaving headroom under the 75 MB limit. CI's archive guard measures it as the sum of the apparent sizes of every file in the archived watch app, uncompressed and before thinning, and fails above 60,000,000 bytes. Thinning only removes content, so this is an upper bound on what App Store Connect measures. MB here is decimal, the unit Apple's limit is written in.
- **NFR-5.** No data leaves the watch. No analytics, crash-reporting, or advertising code.
- **NFR-6.** A privacy manifest declares no tracking, no collected data, and the reasons for any required-reason API. The watch app and the widget extension each have one, `PrivacyInfo.xcprivacy`, because Apple asks for it in the bundle of each executable that uses such an API. The package's modules are linked into those executables statically, so what a module calls is declared by each bundle that links it. The app declares `UserDefaults`, for the App Group's defaults (`1C8F.1`) and for its own, which it copies from once and falls back to (`CA92.1`). The widget extension uses no such API and says so. The archive guard fails a Release in which either manifest is missing or says anything else. The iOS container has no code of ours and holds none (REL-9).
- **NFR-7.** Every user-facing string is in a String Catalog. Each package module has its own, read through `Bundle.module` ([ADR-0019](adr/0019-each-package-module-has-its-own-string-catalog.md)). Dates, numbers, and plurals are formatted for the locale.
- **NFR-8.** The journal store uses data protection, and notes are hidden in Always On and whenever the app is not the active one, so also in the app switcher (15). The store's directory and files are protected until the wearer first unlocks the watch after a restart, so the widget and intents can read it while the watch is locked on the wrist ([ADR-0027](adr/0027-protect-the-journal-until-first-unlock-and-run-without-a-store-that-will-not-open.md)).
- **NFR-9.** The app never deletes or resets the journal by itself. If the store cannot be opened, the app says so, keeps the file, and still offers Reference and unsaved draws. The Journal then says "Your journal couldn't be opened. It hasn't been changed.", and the next launch tries the same file again ([ADR-0027](adr/0027-protect-the-journal-until-first-unlock-and-run-without-a-store-that-will-not-open.md)).

### 12.6 Definition of done

For every issue: a failing test came first; `scripts/check-all.sh` passes; coverage thresholds hold; no suppressions were added; public declarations are documented; this spec is updated if behaviour changed; and the app still launches and draws.

## 13. App Store readiness

### 13.1 The case for guideline 4.3(b)

"Meaningfully different or improved" is argued on four points, each visible in the product and repeated in the review notes:

1. **A different job.** It is a reference for people who already read tarot with physical cards. Search, recents, and the upright and reversed flip serve a table reading. Most tarot apps are draw-and-predict.
2. **A different device.** It is built for the wrist alone and uses what the wrist offers: Double Tap, Digital Crown, complications, Smart Stack, Always On.
3. **A different stance.** No account, no network, no tracking, and draws from the system's secure generator with the rules stated in the app.
4. **A visibly higher standard.** Liquid Glass throughout, full accessibility, and nothing that crashes or stalls.

The store listing avoids the words "fortune" and "prediction" and describes a reference and reflection tool.

### 13.2 Listing

- **REL-1.** Category, age rating, and copy are chosen for a reference tool.
- **REL-2.** Screenshots at each required watch size lead with Reference and the complication, then Draw.
- **REL-3.** The app name is "ChronoTarot" (within the 30-character limit). The App Store record is new, not a resubmission of Wrist Arcana's (*assumed; confirm*).
- **REL-12.** No deck name, screenshot, or listing text uses "Rider-Waite" or "Rider", which U.S. Games Systems claims as trademarks. The free deck is called Roses & Lilies Tarot (1909) (ADR-0042).

### 13.3 Privacy and compliance

- **REL-4.** The privacy label is "Data Not Collected".
- **REL-5.** The app uses only the operating system's cryptography, so the export compliance answer is the standard exemption.
- **REL-6.** Attribution for each deck's art appears in About, taken from the deck's provenance record: the work, then the source of the scans. Every deck in the app is credited, owned or not, because its art ships in the app either way (ADR-0006).

### 13.4 In-app purchase review

- **REL-7.** The Tarot de Marseille is submitted for review together with version 1.0, because Apple requires an app's first in-app purchase to accompany an app version. The paid-apps agreement, tax, and banking details have to be complete in App Store Connect before that submission (ADR-0007).
- **REL-8.** Review notes explain how to reach a locked deck, that purchase happens on the watch, and where Restore is.

### 13.5 Distribution

Wrist Arcana learned that App Store Connect accepts a watch-only app only inside an iOS container target (product type `watchapp2-container`) that holds no code. Removing it broke uploads with a misleading export error.

- **REL-9.** The project has that container target from Epic 1, with no sources, and a shared `ChronoTarot` scheme that archives it, since Xcode makes no scheme for a container on its own. The requirement holds under Xcode 26 (Appendix B). Before the first upload, the owner confirms it still holds under Xcode 27 by a signed export of the `ChronoTarot` archive ([#82](https://github.com/Geoffe-Ga/chrono-tarot/issues/82)); CI archives unsigned and cannot.
- **REL-10.** The archive guard job (12.4) fails if the container, the embedded watch app, or the widget extension the watch app embeds goes missing ([ADR-0028](adr/0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md)).
- **REL-11.** Tests and day-to-day builds use the watch app scheme and never build the container.

## 14. Risks

| Risk | Likelihood | Effect | Response |
| --- | --- | --- | --- |
| Rejected again under 4.3(b) | Medium | Blocks release | Section 13.1; a TestFlight build and review notes that lead with the reference use; appeal with the four points |
| Bundled decks exceed the size budget | Medium | Limits the catalog | Budgets in DATA-2 and NFR-4 checked in CI; the `DeckSource` seam for a later download path |
| StoreKit on watch is unreliable or entitlements need a connection | Medium | Owned decks appear locked | StoreKit's own record on the watch (IAP-3), checked on a device in Airplane Mode before release; if that fails, the stored copy ADR-0039 describes |
| A scan thought to be public domain is not: it comes from a later recoloured edition, or from a source whose terms forbid selling it | Medium | Legal exposure; a deck withdrawn from sale | Public-domain works only; the provenance record (DATA-6); sources with an explicit public-domain or CC0 statement; a lawyer's confirmation before launch (ADR-0005, ADR-0007) |
| A deck or listing name uses someone's trademark | Low | Listing rejected or challenged | REL-12 |
| A bug appears on one supported OS version only | Medium | Broken for part of the audience | Tests run on watchOS 26 and 27 (ADR-0001) |
| The first submission carries an in-app purchase, which gives App Review more to examine | Medium | A slower first approval | Review notes that walk through buying and restoring (REL-8); StoreKit tests (IAP-10) |
| A Liquid Glass effect costs too much on older watches | Medium | Dropped frames | Budgets in NFR-1 and NFR-3 measured on the slowest supported model; DS-3 |
| The watchOS 27 change that made `@State` a macro breaks a common pattern | Low | Build errors | Do not set an initial value and also assign in `init`; do not combine `@State` with other wrappers |
| The macOS 27 runner image is unavailable or changes labels | Low | CI blocked | QE-12; the static and Linux jobs still run |
| UI tests on the watch simulator are unstable | Medium | Pressure to retry | Keep them to a handful; keep logic in the package (QE-8) |

## 15. Decisions

The eight scoping decisions were made by the owner on 2026-12-02 and are recorded as ADRs. The sheet they were made on is kept as [`docs/decisions/2026-12-02-chronotarot-scope.json`](decisions/2026-12-02-chronotarot-scope.json).

| ADR | Decision | Sections affected |
| --- | --- | --- |
| [ADR-0001](adr/0001-support-watchos-26-and-27.md) | Support watchOS 26 and 27 | 5, 6, 12.4 |
| [ADR-0002](adr/0002-card-of-the-day-with-moon-phase.md) | Version 1 adds a card of the day, with a moon-phase stamp on that card only | 7.5, 7.6, 16 |
| [ADR-0003](adr/0003-independent-draws-upright-by-default.md) | Draws are independent, and upright unless reversals are turned on | 7.1, 7.4, 11 |
| [ADR-0004](adr/0004-card-text-drafted-then-owner-edited.md) | Card text is drafted for the project and approved by the owner (amended by ADR-0038) | 8.2, 8.5 |
| [ADR-0005](adr/0005-remaster-the-base-deck-art.md) | The base deck's art is re-sourced from a 1909 printing and re-mastered | 8.3, 14 |
| [ADR-0006](adr/0006-bundle-decks-and-unlock-on-purchase.md) | Decks ship inside the app and are unlocked by purchase | 8.3, 10.3 |
| [ADR-0007](adr/0007-launch-with-public-domain-decks-only.md) | Launch with public-domain decks only: Waite–Smith free (named by ADR-0042), Tarot de Marseille for sale, Thoth left out | 8, 10.5, 13, 14 |
| [ADR-0008](adr/0008-add-claude-review-workflows.md) | Add the Claude review workflows | repository, not product |
| [ADR-0009](adr/0009-adapt-the-claude-workflows-to-the-workflow-audit.md) | Adapt the Claude workflows to the workflow audit (amends ADR-0008) | repository, not product |
| [ADR-0010](adr/0010-generate-the-xcode-project-with-pinned-xcodegen.md) | Generate the Xcode project with a pinned XcodeGen | 9.1, 12.1 |
| [ADR-0011](adr/0011-download-the-watchos-26-runtime-in-ci.md) | Download the watchOS 26 simulator runtime in CI (superseded by ADR-0013) | 12.4 |
| [ADR-0018](adr/0018-code-is-mit-and-card-text-is-cc-by-4.md) | The code is MIT, and the original card text is CC BY 4.0 | 15 |

Two calls were not questions on the sheet. Both follow from the brief and were stated in the sheet's introduction, and neither was changed. They remain defaults, not recorded decisions:

- **Pricing.** The app and the base deck are free, and each premium deck is a one-time purchase (10.2).
- **Sync.** The journal stays on the watch, with no sync (3.2, 8.6).

Still to confirm: a new App Store record (REL-3). The bundle identifiers were confirmed on #13, and the App Group on #37.

The licence is settled (ADR-0018, the owner's ruling on #23, 2026-12-04). The code is under the MIT licence in `LICENSE`. The original card text, `Decks/base-text.json` and `docs/content-style-guide.md`, is under CC BY 4.0 in `LICENSE-TEXT`. Neither covers deck scans and art, which follow each deck's provenance record (DATA-6, ADR-0007), or the skills vendored under `.claude/skills/`, which keep their upstream terms.

Also open, for the owner: whether invisible characters count as blank text (8.5). U+200B ZERO WIDTH SPACE, U+2060 WORD JOINER and U+3164 HANGUL FILLER are not White_Space, so today a title or meaning made only of them passes both TarotCore and the deck tool and shows nothing. Counting them as blank would change what the app accepts, so the rule stays as written until the owner decides (#95).

Also open, for the owner: how Reference search matches and ranks, and whether FR-REF-5 needs rewording (7.2, #34). Search shipped on these defaults, which the owner may revise:

- **Folding.** Case, accents, character width, apostrophe style (including U+02BC) and hyphen style (the hyphen U+2010, the non-breaking hyphen U+2011 and the en dash U+2013 read as a plain hyphen) are ignored, and runs of white space count as one space. Folding uses a fixed `nil` locale, so it never depends on the device, and the Turkish dotless ı stays distinct from i.
- **Ranking.** An exact match comes first: the whole title, the printed numeral as written, a Roman numeral with the same value as a major's numeral, or a number written in digits. Next comes a title that starts with the query at any word (after a space, hyphen or apostrophe). Last comes a keyword, upright or reversed, matched the same way. A card appears once, at its best rank. Ties keep group order, then the deck's running order.
- **Numerals and numbers.** A numeral matches only whole, never as the start of a longer one, and on its value: IV and the additive IIII a Tarot de Marseille prints both find the card numbered 4, in whichever form its deck prints it, and likewise IX and VIIII, XIX and XVIIII. Only the standard and additive forms up to XXXIX are read, so a malformed numeral such as IIIII finds no card by number. Digits find the majors whose deck numeral has that value, then the minor cards of that rank in group order. A typed Roman numeral finds a major by value; it finds a minor card only when a deck override gives that minor a numeral and the query is that numeral exactly as written (after folding), never by value. A major's position number is never used, and numbers above 39 match no major. Spoken number words ("eleven") are not read as numbers. Whether FR-REF-5's dictation path needs number words is still open for the owner (#164, item 4).
- **Untitled cards.** A card the deck prints untitled cannot be found by the title it suppresses, only by its numeral and keywords.
- **Group names.** Searching a group's name returns no group. A suit's name still finds that suit's cards, through the words of their titles.

The platform limits the promise. On watchOS the system keyboard is full-screen and modal, so results appear when the text input commits, not on every keystroke. "As the wearer types" holds for the model, which follows the query with no submit step, but not for the watch keyboard. The owner decides whether to reword FR-REF-5.

Also open, for the owner: how many cards Reference's recents keep, and which views count (7.2, #35). Recently viewed cards shipped on these defaults, which the owner may revise:

- **How many.** The last 5 cards, most recent first, each once. Viewing a sixth drops the oldest.
- **Which views count.** Only opening a card's detail in Reference, from a group, a search result or the recents themselves. Cards viewed in Draw do not count, and neither does a Crown step.
- **No way to clear them.** Reference offers no control to clear the list.
- **What is kept.** Position identifiers only, never a journal entry, an orientation or a deck, so each card shows in the active deck's names ([ADR-0022](adr/0022-list-settings-sit-beside-the-bool-settings.md)).
- **When empty.** With no card viewed there is no recents section, and no empty-state line.
- **Orientation.** Each card opened from the recents, as from anywhere, starts upright.

S1 is settled (owner ruling on #36, 2026-12-12; its row in section 3 says how it is read). The S1 UI test turns the Crown by 4 rotations, about 11.5 s on the watchOS 26.2 simulator, so S1 reads tap on the group, turn, tap on the card. It must hold on every watch watchOS 26 runs on: Series 6 or later, SE (2nd generation) or later, and every Ultra ([Apple Newsroom, June 2025](https://www.apple.com/newsroom/2025/06/watchos-26-delivers-more-personalized-ways-to-stay-active-and-connected/)). Their screens, in points, from the simulator device types' `profile.plist`:

| Case | Watches | Points |
| --- | --- | --- |
| 40 mm | Series 6, SE (2nd generation), SE 3 | 162 × 197 |
| 41 mm | Series 7, 8 and 9 | 176 × 215 |
| 42 mm | Series 10 and 11 | 187 × 223 |
| 44 mm | Series 6, SE (2nd generation), SE 3 | 184 × 224 |
| 45 mm | Series 7, 8 and 9 | 198 × 242 |
| 46 mm | Series 10 and 11 (Series 12 ships with watchOS 27) | 208 × 248 |
| 49 mm | Ultra and Ultra 2; Ultra 3 (Ultra 4 ships with watchOS 27) | 205 × 251; 211 × 257 |

CI runs the S1 UI test on the 46 mm and the 40 mm simulators, the smallest screen. A unit test draws the art beside the development pack's longest title and its longest detail line, for every screen above, and checks the row leaves the meaning's heading and first line above the screen's edge, below the navigation bar the S1 UI test measured there. It runs on the Mac and on the watch simulator, and only the watch draws the watch's fonts.

Crown stepping and card detail shipped on these defaults, which the owner may revise:

- **Haptic.** Each move from one card to another plays the selection haptic. None plays as a list first settles, for the same card, or while the screen is dimmed in Always On.
- **Snapping.** The list settles card by card, with a card aligned.
- **Art.** Draw and Reference share one detail page. The art sits beside the card's heading, at 0.36 of the row's width where the page is tall enough. The page measures its safe height and leaves the row of art and heading what remains above the first meaning's heading and first line. The row is as tall as the taller of the two, so the art narrows until its own height fits, then further while the heading, which gains the width, is still too tall. It never narrows below 44 pt, so it stays a card rather than a swatch. On the 40 mm and 46 mm simulators the safe height holds it to about 49.5 and 52 pt wide; 0.36 of the row would be 55 and 72.
- **Heading.** The card's name is set in the headline style, bold, rather than Draw's larger card title, and its details (orientation, numeral, group) share one line separated by middle dots, so the heading fits beside the narrowed art.
- **Draw's Done.** In Draw's detail sheet, Done sits at the foot of the page, below the note action, not above the art, where on the 40 mm watch it pushed the meaning below the screen (y 188.5 of 197). The sheet's own close button stays at its top. With Done at the foot, Draw's meaning starts at y 143.5 on the 40 mm simulator.
- **Text size.** S1 is measured at the default text size. At the largest accessibility sizes (AX5) the meaning cannot be on screen without a scroll on any watch, and the page scrolls to it; the art keeps its minimum width.
- **Chips.** Keyword chips merge when closer than 6 pt. Under Reduce Transparency or Increase Contrast they are filled with the card-back colour and edged like the orb.
- **Flip.** Reference's Flip sits in the toolbar's top trailing slot.
- **VoiceOver.** The keywords read as one list, with no heading.

Also open, for the owner: how the Journal groups and pages (7.3, #38). The list shipped on these defaults, which the owner may revise:

- **Which day.** An entry is grouped under its date in the zone it was drawn in (8.6), not the watch's zone now. An entry whose recorded zone this version does not know is grouped in the watch's zone. A date includes its era and whether its month is a leap month, so calendars that reuse a year number or a month number (Japanese, Chinese) never merge two days.
- **One section per day.** Entries from the same date share one section even when travel interleaves them with another date's entries by instant. Sections run newest date first, and the entries within one newest first.
- **Headers.** A day's header is its date in the locale's abbreviated style, year included, with no "Today" or "Yesterday".
- **Row time.** A row's time is the draw's time in the zone it was drawn in, in the locale's short time style.
- **Pages.** 50 entries per page. The next page loads when one of the last 10 loaded rows appears. A page asked for while a reload runs loads once the reload ends. A page that cannot be read is reported at the end of the list, and is asked for again when one of the last rows next appears. A reload on screen keeps as many entries as were already loaded.
- **Cost of a reload.** While the Journal is on screen, keeping its place means a reload, after a save, after a delete or on returning to the Journal, reads every loaded row again, up to all 5,000. While another page is on screen, a change of page or a save reads only the newest page, at most 50 rows, and keeps the older rows as they were loaded, so the wearer returns to the same place with a new draw already at the top; the reload on return then brings the older rows up to date. If an entry's detail is open and its entry is not on that page, that one entry is read too. If a page or more of new draws was saved since the last load, the older rows are dropped, and load again as pages, rather than leave a gap (#182).
- **Thumbnail.** A row shows its card's thumbnail lying as it was drawn, beside the name. A row whose deck cannot be found shows a plain placeholder of the thumbnail's size; entry detail's placeholder in the deck's colours is FR-JRN-10's (#39).
- **Note preview.** The start of a note shows on one line under the row, and is hidden in Always On and once the app is left.
- **VoiceOver.** A row is still read as name, orientation and deck. The time is read after it as the row's value, and day headers are headings.

Also open, for the owner: details of Journal entry detail (7.3, #39). Entry detail shipped on these defaults, which the owner may revise:

- **Page.** Entry detail uses the card detail page Draw and Reference share: the art beside the card's name, with "Reversed" (when reversed) and the deck's name on one line under it, then the date and time, the meaning under the heading "Meaning when drawn", and the note. Tapping a row opens it; the system's Back closes it. Opening it reads no page of the journal. A reload keeps it open unless its entry is gone from the journal: an entry that a reload's window no longer reaches, such as the oldest loaded entry after a save, keeps its detail, and if the journal cannot be read to check, the detail stays.
- **Date shown.** The date and time of the draw in the zone it was drawn in, as day grouping uses, in the locale's abbreviated date and short time, with no zone name. An entry whose recorded zone this version does not know is shown in the watch's zone.
- **Placeholder colours.** If the deck is found but its art cannot be decoded, the placeholder is the deck's gradient, top to bottom, with the art-unavailable emblem, and VoiceOver reads it as "Card art unavailable", as for a deck that cannot be found; art that decodes stays decorative. If the deck itself cannot be found, the placeholder is the neutral card-placeholder colour with the emblem, and VoiceOver reads it as "Card art unavailable": the entry does not save the deck's colours, so no schema change was made. While the art is being looked up, the placeholder is plain. A plain placeholder has the deck's own proportions when the Journal has already found the deck, so the art does not change shape as it arrives, and 11 by 19 otherwise.
- **Locked and refunded decks.** An entry of a deck the wearer does not own shows its art only if the card is one of the deck's preview cards (IAP-8, [ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)). Otherwise its row has a plain placeholder, and its detail the one in the deck's colours. The entry stays readable either way.
- **What detail omits.** No keywords (the entry does not save them) and no link to the card in Reference.
- **Note.** Shown read-only under the heading "Note", and hidden in Always On and once the app is left. An entry without a note shows no note section and no empty-note line until #40 adds the editor.
- **Failed deck lookup.** Not reported as an error: the entry is readable, so only the art falls back.
- **VoiceOver.** The heading reads name, orientation and deck, as the row does. The line under the name is not read again.

Also open, for the owner: how Draw's reveal keeps the turning card within its frame (UX-1, #192). The reveal shipped on these defaults, which the owner may revise:

- **Perspective.** The card turns over with SwiftUI's default `perspective: 1`, which puts the eye the card's longer side away, so mid-turn its near edge is drawn taller than the frame.
- **Shrinking to fit.** To stay within its frame the card is made smaller mid-turn by exactly that magnification. Edge on, an upright card is 27/38 ≈ 71% of full size for an 11:19 card, and 50% for a square card or a wider one. A reversed card, which also turns in its own plane, shrinks edge on to about 41% for an 11:19 card, where it would be about 58% without perspective. Face down and face up it is full size.
- **The alternatives.** `perspective: 0` would turn the card flat, with no depth, and keep an upright card at full height throughout. A perspective between 0 and 1 would trade depth for size.
- **Card detail.** Card detail's flip turns only in the card's plane, with no 3D turn, so none of this applies to it. Reduce Motion's cross-fade turns nothing and is never scaled.

Also open, for the owner: how far UI tests run with reduced motion (QE-8, #188). The launch argument shipped on these defaults, which the owner may revise:

- **What it proves.** One UI test launches with `-ChronoTarotUITestReduceMotion`, reads that the features chose the cross-fade, and draws a card whose cross-fade reveal ends by itself. The suite is not run a second time with reduced motion: that would double the watch legs' UI-test time, and the package's tests already check each cross-fade (UX-2).
- **How it is read.** A UI test cannot see an animation's look through accessibility, and timing one would be flaky. So in a Debug build launched with the argument, the draw stage lays a one-point accessibility element, `debug.revealStyle`, which gives the reveal style the stage chose from the Reduce Motion it read itself, "cross-fade" or "turn over". The probe sits in the reveal rather than at the root, so the test proves the reveal saw the override (#195).
- **How it is set.** The root writes `\._accessibilityReduceMotion`, SwiftUI's settable form of the setting the features read through `\.accessibilityReduceMotion`, so no feature has a flag of its own. The argument only turns Reduce Motion on, never off.

Also open, for the owner: details of notes and deletes (7.3, #40, #41, #279). They shipped on these defaults, which the owner may revise:

- **Where notes are edited.** From the Journal's entry detail and from Draw's card detail, in one editor: a text field with the characters left under it, Save, Delete Note when the entry has a note, and Cancel. Card detail's action reads Add Note or Edit Note. A card whose save failed has no entry, so its action stays disabled and VoiceOver's hint says why.
- **Cleaning.** "Blank" lines are lines of white space only. Tabs become spaces, every line-ending form becomes one line break, and the 500 characters are counted as the wearer sees them, after cleaning. A draft longer than that says only the first 500 characters are kept; the save keeps them.
- **Two editors.** Draw's card detail and the Journal's entry detail edit the same note. The editor starts from the note as the journal holds it when it opens, and Draw shows a note edited in the Journal when its page comes back ([ADR-0026](adr/0026-draw-edits-notes-through-the-journal-editor-appshell-hands-in.md)).
- **Cancel and failure.** Cancel, or dismissing the editor, writes nothing. A save writes the draft as it was when Save was tapped. A save that fails keeps the draft, says why, and plays the failure haptic; a note for an entry deleted meanwhile says the entry no longer exists. A note saved plays the success haptic.
- **Swipe delete.** No confirmation, and not offered while choosing entries.
- **Selection.** Select sits at the top left, level with the clock, and is Done while choosing: under the last day, where it was first, it was easy to miss (#279). Choosing puts a checkmark on each row, and a bar at the foot, which stays in view however long the journal, with Select All and the delete. The delete shows a bin and the count, because a small watch has no room for its words; VoiceOver reads "Delete N Entries", and it asks "Delete N entries?" first. Delete All is offered only while choosing, under the last day of the list, away from Select All. It asks "Delete all N entries? This can't be undone." with the journal's whole count, not just the rows loaded.
- **Select All.** It chooses every entry the journal holds when it is tapped, pages not loaded included, and a draw saved afterwards is not among them. Once all are chosen the button is Deselect All. Tapping one row then unchooses that one alone, and the button is Select All again, as it is when a new draw is listed. Done, a tap on a row, or leaving the page while the journal is being read calls it off. An entry that a reload finds gone is no longer chosen, and the count says so. At the accessibility text sizes the button shows an icon where its words do not fit beside the count; VoiceOver still reads the words. Reading every id costs about what reading every entry does: 0.16 s for 5,000 on a Mac, not yet timed on a watch.
- **One delete at a time.** A delete asked for while another runs, such as a quick second swipe, waits its turn and then runs; none is dropped. A delete that works does not hide the failure of one just before it, unless it is a retry of that delete. While a delete runs, Delete N Entries and Delete All are disabled.
- **Delete from detail.** Entry detail has a Delete Entry button, which asks "Delete 1 entry?" and then returns to the list.
- **Failure.** A row leaves only once the store has deleted it. A delete that fails leaves every row and says the entries could not be deleted, beside what was used: under Delete All; at the top of the list for Delete N Entries, whose button is in the bar, and for either if the wearer tapped Done meanwhile; under the row that was swiped; and for a delete asked from an entry's detail, in that detail, which stays shown, and under its row. The list scrolls only as far as shows the whole line, and VoiceOver reads it aloud instead. After a Delete All that fails, every entry's detail says so too, since none was deleted. The line goes when another delete or Select All is asked for, or a reload works. A count that fails before Delete All says the entries could not be counted, so nothing was deleted, in the same place as a failed Delete All (#265). A Select All that cannot read the journal says at the top of the list that the entries could not be selected, and leaves the choice as it was (#279). A delete of an entry the list does not hold, such as one opened from a widget, is told at the top too, but the list does not scroll to it. Fuller failure handling, such as a journal that cannot be opened, is #42's.
- **Hiding the note.** Hidden in Always On and once the app is left, in the editor, on card detail and in entry detail, as the row's preview is.
- **What hides a note, and what is proved.** Every view that shows a note marks it with one modifier, `privateNote()` in DesignSystem, and a test fails if a view uses `privacySensitive()` instead. It does two things. It marks the note `privacySensitive()`, which Apple documents that watchOS redacts in Always On ([Designing your app for the Always On state](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state)). And it redacts the note itself whenever the app's scene is not active (owner, 2026-12-29, #199), because for the app switcher Apple says only that the system takes a snapshot as the app goes to the background ([`WKSnapshotRefreshBackgroundTask`](https://developer.apple.com/documentation/watchkit/wksnapshotrefreshbackgroundtask)). A hidden note is a grey bar in place of each line, so nothing around it moves. The package's tests draw the row's preview, entry detail's note and card detail's note redacted and with the app left, and check that each changes. On the watchOS 26.2 simulator, leaving the app drew the note hidden as the scene became inactive and again in the background, before the app was suspended, and the editor's field was hidden like the rest. The simulator cannot open the app switcher from a test, so a person checks it on a watch ([release checklist](release-checklist.md)). Two limits: the system's own text input, open over the editor, is not the app's to hide; and Apple does not say that VoiceOver skips a redacted note.

Also open, for the owner: how an untitled card is named to VoiceOver (8.5, #153). It shipped on these defaults, which the owner may revise:

- **Position name.** Every resolved card keeps the base text's title as its position's name, whatever the deck's override says. VoiceOver reads a card by its title, or, for a card the deck prints untitled, by its position's name; the card still shows its numeral and art, with no title.
- **Where.** Draw's reveal and card detail's heading, Reference's group rows, recent cards, search results and card detail's heading, and the Journal's rows and entry detail's heading. The Journal's notes, deletes and their confirmations name no card.
- **Journal entries.** An entry saves the name the card showed, which for an untitled card is its numeral, and no position name, so the journal's schema is unchanged. The Journal finds the position's name in the entry's deck, which it already looks up for the rows' art, when the entry saved the name the deck shows for that card now. Until the deck is found, or if it cannot be, VoiceOver reads the name the entry saved, which for an untitled card is the numeral. Saving the position's name with each entry would close that gap, at the cost of a second journal schema.
- **Search.** Unchanged: an untitled card is not found by its position's name (the untitled-cards default under Reference search above, #34).

Also open, for the owner: what the "Draw a card" intent answers (7.6, #51). It shipped on these defaults, which the owner may revise:

- **Saved.** "The Star, upright." and then the whole meaning for that way up, as the deck holds it; "reversed" for a reversed card.
- **Not saved.** "Not saved to the journal." comes between the card and its meaning, so it is heard before a long meaning. When the journal cannot be opened, the line there is "Not saved, because your journal couldn't be opened. It hasn't been changed."
- **No deck.** "The deck could not be opened, so no card was drawn. Try again."

Also open, for the owner: what the "Look up a card" intent answers, and the phrases for both intents (7.6, #52). They shipped on these defaults, which the owner may revise:

- **Answer.** "Three of Swords, upright." and then the whole upright meaning, as the active deck holds it. The reversed meaning is not offered.
- **No card, or no deck.** "That card is no longer in ChronoTarot. Choose another card." and "The deck could not be opened, so the card could not be looked up. Try again." A list or a search with no deck to read says "The deck could not be opened. Try again."
- **Asking.** With no card named, Siri asks "Which card?"
- **Phrases to draw.** "Draw a card in ChronoTarot", "Draw a card with ChronoTarot", "Draw a tarot card with ChronoTarot".
- **Phrases to look up.** "Look up a card in ChronoTarot", and, with a card's name, "What does the … mean in ChronoTarot", "What does … mean in ChronoTarot", "Look up the … in ChronoTarot", "Look up … in ChronoTarot". The forms without "the" are for names that start with it, such as The Fool.

Also open, for the owner: the card of the day (7.5, #54). It shipped on these defaults, which the owner may revise ([ADR-0032](adr/0032-the-journal-is-the-only-record-of-the-card-of-the-day.md)):

- **Where it is offered.** On Draw, beside the gear, level with the clock: a moon symbol over the one word "Today", then today's moon phase over the same word (#281). VoiceOver reads "Draw today's card", then "Today's card" and the phase. It is 44 pt tall and 55 pt wide at every text size, so it ends before the clock on the 40 mm watch and takes no height from the page. Where larger text leaves the word no room, the symbol stands alone. The control is not shown while a draw runs, like the gear, and there is none over a card or on the deck-failure screen. The orb and Double Tap still draw ordinary cards.
- **Before the journal has answered.** VoiceOver reads the control as "Card of the day", which claims neither. A tap on it, or on "Today's card", only looks: it never draws.
- **Drawing it.** The same ceremony as any draw, with reversals, the chosen deck and Quick reveal applied.
- **Seeing it again.** The card shows face up at once, with no draw or reveal haptic, and its note can be edited.
- **The stamp.** The phase's symbol and name, over the revealed card, in card detail above the meaning, under the time in the Journal's rows, and under the date in entry detail. Over the card, the name gives way to the symbol where the card is too narrow for it on one line, as on the 40 mm watch; card detail always shows both. VoiceOver reads "card of the day" and the phase at the end of the card's label.
- **When the day turns.** A card on show stays until it is put away. The control behind it invites again at once, or as the app comes back to the front, and nothing is drawn.
- **Deleted.** The invitation returns, and another card can be drawn that day. A card deleted while Draw, or a tap on the widget, is still reading it is not shown. One already on show, or just drawn, stays until it is put away.
- **Not saved.** The card is shown and said not to be saved. The invitation stays, and draws another card.
- **The journal cannot be read.** A tap draws nothing, plays the failure haptic, and says "The card of the day needs your journal, which couldn't be read" until the next request. At launch nothing is said.
- **The deck is gone.** The card shows in the words the journal kept, with a placeholder for its art, no keywords, and the active deck's colours behind it.

Draw's first page ships on these defaults, which the owner may revise. They follow the owner's feedback of 2027-01-02, after using the app on a watch: fewer words, a bigger orb that looks like a button and draws the eye by moving, and the gear level with the clock (#281). They replace those of #175, and keep its rule that the orb lies whole above the page indicator, where a tap would turn the page (S2):

- **Level with the clock.** The gear and the card of the day's control lie at the top left, over the page and not in a stack with it, so they take no height from it and nothing moves as they come and go. They are centred in the clock's strip, or at the very top where the strip is shorter than 44 pt, as on the 40 mm watch. They are not a toolbar: on watchOS 26.2 the navigation bar a toolbar needs is 7.5 pt taller than the strip at 40 mm and 9 pt at 46 mm ([ADR-0043](adr/0043-draws-controls-lie-level-with-the-clock.md)).
- **Layouts.** The stage is the whole page less 4 pt of padding. It measures the height the page gives it and takes the first of two layouts that fits: the deck's name 8 pt above the orb; and, where the words leave the orb less than 44 pt, a 44 pt orb and every word under it in a scroll view.
- **Words.** The deck's name (FR-DRAW-1), the not-saved line (FR-DRAW-4) and the line saying the card of the day could not be read never give way. Nothing says to tap the orb. Its VoiceOver label is still "Draw a card".
- **Orb.** The orb takes 0.6 of the stage's width, within the height the words leave, centred in it, and never less than 44 pt. It is the screen's primary action, which Double Tap presses, in every layout.
- **Per screen.** At the default text size on the watchOS 26.2 simulators, every screen takes the first layout, and the orb has its whole 0.6, about twice what it had:

  | Screen | Orb before #281 | Orb now | Orb ends at y | Page indicator at y |
  | --- | --- | --- | --- | --- |
  | 40 mm | 57 pt | 90 pt | 163.5 | 183 |
  | 41 mm | 45.5 pt | 98 pt | 179.5 | 198 |
  | 42 mm | 46.5 pt | 105 pt | 185.5 | 206 |
  | 44 mm | 47.5 pt | 103 pt | 189.5 | 209 |
  | 45 mm | 56 pt | 111.5 pt | 202.5 | 224 |
  | 46 mm | 51 pt | 117.5 pt | 205 | 230 |
  | 49 mm Ultra and Ultra 2 | 49 pt | 115.5 pt | 205 | 233 |
  | 49 mm Ultra 3 | 52.5 pt | 119 pt | 210 | 239 |

- **The button.** Light falls on the orb's top and shade gathers at its foot, both drawn under its glyph, two cards. It stands on a base of its own colour, half as bright, that shows for 0.075 of its diameter under it, with a soft shadow. Under a finger it sinks 0.8 of that and dims by a tenth in 0.2 s, and springs back. The glass is not the system's interactive glass, which swells and whitens under a finger (ADR-0043). The opaque style, for Reduce Transparency and Increase Contrast, has the same face, base and press, and its 3:1 edge. The glyph reads at 4.5:1 on the lightest and the darkest of the face, at rest and pressed, in every deck.
- **Drawing the eye.** The orb rests for 1 s, then a band of light crosses it in 1.4 s, every 4 s. As every second glimmer ends, twelve sparks fly out from behind the orb and fade in 0.9 s, in the same directions each time, at most 0.06 of its diameter above and below it. It starts again from rest whenever it has been stopped, and waits for the deck's colours.
- **Text size and the not-saved line.** Where the stage scrolls, the orb is at its top, so it is on screen and can be tapped from the start, and the words are under it, what went wrong first (#58).
- **Over a revealed card.** "Reversed" is one whole word, above the info button where the card is too narrow for both. "Scroll" and its finger stay whole too. The scroll hint's word and finger give way to it or to the not-saved line where they do not all fit (A11Y-2, #58); the card still bounces.
- **Tests.** A unit test measures Draw's words on each of the eight screens above, at the stage's width, and checks that the orb takes its whole 0.6, lies inside the stage, and, with its base and its sparks, above the page indicator, from frames measured on the simulators. CI runs every UI test, Double Tap's included, on the 46 mm and the 40 mm simulators.

The hint that a revealed card scrolls away follows the owner's rulings of 2026-12-09 and 2027-01-02 (#280). The details are defaults, which the owner may revise:

- **When.** A face-up card has been on screen for 8 seconds, with the app active, nothing open over it, and no touch. A touch that leaves the card there, a sheet closing, a return to Draw's page or to the app, the end of Always On, and a new card each start the 8 seconds again. VoiceOver's Back to Draw action counts as putting a card away, as before.
- **What.** The card bounces three times, each lower than the last, in about two seconds, with "Scroll" and a pointing finger at its top. It then rests with both showing, and bounces again after 8 more quiet seconds. With Reduce Motion the word and finger show and nothing moves. What can be tapped never moves with the bounce.
- **When it ends.** At once on a touch, a sheet, a change of page or Always On. A swipe works throughout, wherever on the stage it starts.
- **For good.** The first card the wearer puts away retires it, under the key `scrollHintRetired`. The hint before it, "Swipe up to draw again", was stored under `swipeHintRetired`, which is no longer read, so a wearer who learned that one sees this one until their next swipe. ADR-0020 describes the earlier key.

A card's art at the full width of the screen shipped on these defaults, which the owner may revise (#280):

- **Where.** In the detail page that Draw, Reference and the Journal share, a locked deck's preview cards included. Cards a locked deck does not preview have no page, and so no art to open (ADR-0035).
- **Opening and closing.** A tap on the art opens it in a sheet, whose own close button returns to the page as it was. The Digital Crown scrolls the art while the sheet is open and the page after it.
- **The way up.** As the art lies on the page: a reversed card opens reversed.
- **VoiceOver.** The art on the page is a button, "Enlarge Card". The art at full width is an image read as the card is.
- **Placeholders.** Art still being read, or gone, opens nothing.
- **Memory.** The art is decoded again for that width in a loader of its own, which drops it as the sheet closes (NFR-3).
- **Sharpness.** Full width asks for more pixels than a deck ships. Card images are 308 × 532 (8.3); a 46 mm screen is 416 pixels wide, so the art is enlarged by about a third there, and by about a twentieth on a 40 mm screen, 324 wide. Every pixel a deck ships is used. Sharper art needs larger images in the packs.

Also open, for the owner: the card of the day on the watch face and in the Smart Stack (7.6, #55). It shipped on these defaults, which the owner may revise ([ADR-0033](adr/0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md)):

- **Words.** Before the draw: "Draw today's card", or "Draw" in the circular family. After it: the card's name, with the phase in the rectangular family, "The Moon · Waxing Gibbous", or "The Moon, Reversed · Waxing Gibbous". The smaller families do not say that a card is reversed; VoiceOver does in all four.
- **Not known.** If the journal cannot be read, "Card of the day", and in the rectangular family "Open ChronoTarot to check". VoiceOver reads both lines in all four.
- **A tap.** It opens the card's entry in the Journal. With no card it opens Draw and draws nothing. A note being written is left open.
- **Privacy.** The card's name and phase are marked as sensitive, so watchOS hides them when the wearer has it hide sensitive complications, while the watch is locked or in Always On. The invitation is not hidden. A note never shows.
- **Smart Stack.** The widget is offered from 6:00 to 10:00 on days with no card yet, and at no other time.
- **No art.** The families show words and symbols only.

Also open, for the owner: the control that draws a card (7.6, #56). It shipped on these defaults, which the owner may revise ([ADR-0034](adr/0034-the-draw-control-opens-the-app-and-asks-draw-to-draw.md)):

- **Name and symbol.** "Draw a card", with the `sparkles` symbol the App Shortcut has.
- **Description.** "Opens ChronoTarot and draws a card."
- **It opens the app.** The card shows on Draw, as any draw does. Siri and Shortcuts still draw without opening it.
- **Two quick presses.** They draw one card. A press once the card has landed draws another.
- **A note being written.** It stays open and nothing is drawn.

Also open, for the owner: the Decks list and the active deck (7.4, #43). They shipped on these defaults, which the owner may revise ([ADR-0030](adr/0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md)):

- **Where.** The decks are a section of Settings, "Decks", below the two switches.
- **Order.** Owned decks first, then the others, each part in the order the app finds its packs. Choosing a deck does not move it.
- **A deck that is not owned.** Its name with "Not owned" under it. Tapping it opens its page (#45, below).
- **A choice that cannot be used.** The free deck is used and the choice stays stored, so the deck is active again if it is restored. The wearer is told when it is no longer owned (IAP-4, below).
- **A card on show.** It keeps its deck's name, art and colours until it is put away. The draw control behind it already has the new deck's.
- **Reference.** It stays on the page it was on, in the new deck's names and art.
- **If the decks cannot be read.** "The decks could not be loaded. Open Settings again to retry." There is no Retry button, because opening Settings reads them again.
- **Debug builds.** They list the premium test deck as not owned, as a wearer would first see a deck for sale. Only a UI test's launch argument makes it owned from the start.

Also open, for the owner: what a deck the wearer does not own shows (7.2, 7.4, #45). It shipped on these defaults, which the owner may revise ([ADR-0035](adr/0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md)):

- **The page.** Tapping such a deck in Decks opens a page with its name, its preview cards two to a row, its description, and its price on a Buy button.
- **The description.** The manifest has no description, so the page shows its provenance's `work`, which names the work and its maker. Copy written to sell a deck would need a new field in the pack.
- **Words on the page.** "Buy for" and the price on the button, or "Buy" alone, dimmed, when there is no price. "Checking the price…" while it is asked for. "The price could not be loaded. Check your connection, then open this deck again." when it cannot be had. "Buying…" during a purchase. "Waiting for approval", in place of the button, after Ask to Buy. "The deck was not bought. Try again." after a failure, "Buying a deck needs an internet connection. Connect, then try again." with none, "The App Store could not confirm this purchase. Close the app, then open it to check again." when its signature does not hold, and nothing after a cancellation. "You own this deck" with the button "Use This Deck" once it is owned, and "Draw and Reference use this deck" once it is in use. VoiceOver's hint on the row is "Shows its preview cards and price".
- **Buying does not switch decks.** The page offers "Use This Deck" and the wearer decides.
- **Where Reference shows it.** Below the active deck's groups, under "Decks You Don't Own": the deck's name and "4 preview cards", then those cards, each with its detail and Flip.
- **A long deck name.** It is the title over the deck's preview cards in Reference, where watchOS fades out what does not fit ("Premium Test Deck" on 40 mm and 46 mm). The row that opens the list shows it whole.
- **What Reference leaves out.** Search and the recent cards cover the active deck only, so viewing a preview card is not remembered.
- **A deck bought while its preview is open in Reference.** The deck leaves the list and its preview pages close.
- **A refund with something open.** A card on show in Draw and an open journal entry keep their art until they are closed. Everything read after the refund follows the rule.
- **Debug builds.** The price for the premium test deck is "$0.00", and buying it lasts until the app closes.

Also open, for the owner: how the interface wears the active deck's colours (DS-6, #44). It shipped on these defaults, which the owner may revise ([ADR-0040](adr/0040-the-interface-colours-are-derived-from-the-decks-theme.md)):

- **Chips.** Keyword chips take the deck's dark surface colour, the lightest of its gradient, and not its accent, so white words read on them.
- **A locked deck's page.** It wears the active deck's colours, Buy included, and does not preview its own.
- **Colours that cannot carry text.** They are adjusted in the interface, and the deck is not rejected. Neither development deck needs it.
- **Toggles.** They follow the deck, and are no longer the system's green.
- **Widgets.** The widgets, the complications and the control do not follow the deck, so FR-DECK-2 does not apply to their colours. They show no deck's name or art.
- **Behind a sheet.** The active deck's gradient, dimmed and opaque, in Settings, Draw's card detail and the note editors. The system's ground let a pale card or the orb show through, and grey words and button labels over them fell below 4.5:1 (A11Y-3, #58).
- **What stays the system's.** A sheet's close button, back buttons and the page dots. The close button's cross is always white, which cannot be read on a light accent.

Also open, for the owner: Restore Purchases (IAP-5, #47). It shipped on these defaults, which the owner may revise:

- **Where.** The last row of Decks in Settings, and below Buy on the page of a deck that is not owned. Reference lists such decks too, but sells nothing, so it has no button.
- **Words.** "Restore Purchases" on the button, and "Restoring…" while it runs. Above it, where the button was when it was tapped, how it ended: "Your purchases are restored", also when none was missing. "No purchases were found for this Apple Account". "Restoring purchases needs an internet connection. Connect, then try again." "Purchases were not restored. Check your connection and your Apple Account, then try again." after a cancellation or any other failure. "The App Store could not confirm a purchase. Close the app, then open it to check again." when a signature does not hold.
- **A cancellation is not silent,** unlike a purchase's. Developers have reported that StoreKit says "cancelled" when there is no connection, which was not checked here.
- **Haptics and VoiceOver.** Success when purchases are restored, failure when something went wrong, and nothing when none was found or it was cancelled. VoiceOver reads the line aloud as it appears.
- **Settings closed meanwhile.** The restore goes on and a deck still arrives, but nothing says how it ended.

Also open, for the owner: the notice that the deck in use is gone (IAP-4, #47). It shipped on these defaults, which the owner may revise ([ADR-0039](adr/0039-storekits-record-on-the-watch-is-the-ownership-cache.md)):

- **Words.** The title "Deck no longer available". Then, with the names from the packs: "Premium Test Deck is no longer available. Draw and Reference now use Development Deck. If you bought it, use Restore Purchases in Settings." One button, "OK".
- **Where.** An alert over whichever page shows, not a line on Draw.
- **When.** After the card has landed and whatever is open has closed. It comes back at the next launch until "OK" is tapped, and then not again for that loss.
- **A deck not in use.** Losing it brings no notice. Decks lists it as not owned.
- **A chosen deck that leaves the app in an update.** No notice either, because its name is no longer known.

Also open, for the owner: About (FR-SET-1, REL-6, #60). It shipped on these defaults, which the owner may revise:

- **Where.** The last row of Settings, "About", which opens a page.
- **Words.** "About". "Version 1.0", the version alone with no build number. "ChronoTarot is for reflection and entertainment. The meanings are traditional associations, not predictions or advice." "Every draw is a fresh shuffle of the whole deck, so the same card can come up twice in a row." Under "Privacy": "ChronoTarot collects no data about you and makes no network requests of its own. Purchases go through Apple's App Store. Your journal and settings are kept on this watch, and ChronoTarot does not upload or sync them." Under "Deck Art", each deck's name, work and source. "The credits could not be loaded. Open About again to retry." when the decks cannot be read.
- **What the privacy statement leaves out.** Backups. The app does not keep its journal out of the backups watchOS makes, and nobody has checked whether one holds it, so the statement says only what the app itself does.
- **Which decks.** Every deck in the app, owned or not, in the order the app finds its packs.
- **What of the provenance.** The work and the source, in the manifest's own words and language. The rights basis is not shown.
- **Web addresses.** Plain text that wraps, not a link, because watchOS has no browser to open one in. VoiceOver reads the whole address.

## 16. Suggested epics

A starting outline for `spec-decomposition`, ordered so the skeleton lands first and the app is demoable after every issue. The skill may merge or split these.

| # | Epic | Skeleton issue | Delivers |
| --- | --- | --- | --- |
| 1 | Walking skeleton | Project, package, and container target; strict compiler settings; macOS CI jobs; the app opens on Draw and draws from a three-card stub deck into an in-memory journal | Every area reachable with stub data; build, tests on watchOS 26 and 27, and archive guard green |
| 2 | Decks and content | Manifest schema, decoder, and one fixture pack | Deck tool, validation, provenance records, the Waite–Smith art re-mastered from a 1909 printing, the drafted and approved base text, `DeckLibrary` |
| 3 | Draw | Engine and `DrawService` behind the existing control | Reveal, reversals, haptics, Double Tap, save-failure handling |
| 4 | Reference | Groups, list, and detail from the real library | Search, recents, flip, Crown stepping |
| 5 | Journal | SwiftData schema version 1 and a plain list | Day grouping, paging, notes, the three delete flows, migration tests |
| 6 | Premium decks | Catalog and a fake entitlement provider | StoreKit provider, purchase and restore flows, locked previews, deck theming, and the Tarot de Marseille with its own titles, numbering, and text |
| 7 | System surfaces | One intent and one widget with stub content | Card of the day with its moon-phase stamp, complications, Smart Stack, Shortcuts, controls |
| 8 | Release | Privacy manifest and accessibility audit in CI | Performance checks, listing, review notes, TestFlight |

DesignSystem tokens and components are built inside the epics that first need them, starting in Epic 1, so there is no horizontal "build the design system" epic.

## Appendix A: Wrist Arcana parity

| Wrist Arcana | ChronoTarot |
| --- | --- |
| Three swipeable areas, Draw in the middle | Kept (6.1) |
| One-tap draw with a pause and a haptic | Kept; the pause becomes a skippable reveal (UX-1) |
| Full-height preview, then detail | Kept (FR-DRAW-5, FR-DRAW-6) |
| Upright draws only | Upright by default; reversals are a setting (FR-DRAW-3) |
| Draws avoid repeats within a session | Changed to independent draws (RNG-4) (ADR-0003) |
| Notes of up to 500 characters, sanitized | Kept (FR-JRN-4) |
| Journal shows the latest 100 | All entries, paged and grouped by day (FR-JRN-1, FR-JRN-2) |
| Swipe delete, multi-select delete, clear all | Kept (FR-JRN-5 to FR-JRN-7) |
| Storage warnings and "delete oldest 50" | Removed (2.3) |
| Reference by suit, with meanings and keywords | Kept, plus search, recents, and flip (7.2) |
| Suits shown as emoji | Deck-supplied names and DesignSystem symbols |
| Siri and Shortcuts draw | Kept, without the UI delay; lookup intent added (7.6) |
| Hidden deck picker behind a flag | Real catalog, purchases, and theming (7.4, 10) |
| Database reset when migration fails | Never (NFR-9) |
| No complications or widgets | Added (FR-SYS-4) (ADR-0002) |

## Appendix B: Platform facts and their sources

Checked on 2026-12-02.

| Fact | Source |
| --- | --- |
| watchOS 27.0 and Xcode 27 were released on 2026-09-14; App Store submissions with the 27 SDKs opened that week | [Apple releases](https://developer.apple.com/news/releases/); [9to5Mac](https://9to5mac.com/2026/09/10/apple-now-accepting-app-store-submissions-built-for-ios-27-macos-27-more/); [MacTech](https://www.mactech.com/2026/09/10/app-store-submissions-now-open-for-the-latest-os-releases/) |
| From April 2027, watchOS submissions must use the watchOS 27 SDK | press reports of Apple's announcement, for example [WebProNews](https://www.webpronews.com/apple-opens-app-store-submissions-for-ios-27-macos-27-and-all-new-sdks) |
| `glassEffect`, `Glass` (`regular`, `clear`, `identity`, `tint`, `interactive`), `GlassEffectContainer`, `glassEffectID`, `glassEffectUnion`, `glassEffectTransition`, the glass button styles, `scrollEdgeEffectStyle`, and `backgroundExtensionEffect` are available from watchOS 26.0. No glass API is new in 27 | Apple documentation, for example [`glassEffect(_:in:)`](https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)) and [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) |
| Liquid Glass guidance: control layer only, use sparingly, group in containers, do not layer glass | [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass) |
| In watchOS 27: `TabView` selection updates at the halfway point; `@State` is a macro; `WKExtension` is deprecated; `GeometryProxy.concentricCornerRadii` is new; app entities are limited to 10 MB in total | [watchOS 27 release notes](https://developer.apple.com/documentation/watchos-release-notes/watchos-27-release-notes) |
| `MeshGradient`, `navigationTransition`, `matchedTransitionSource`, and `handGestureShortcut` are available from watchOS 11; `sensoryFeedback` from watchOS 10 | Apple documentation for each symbol |
| StoreKit `Product` and `Transaction.currentEntitlements` are available from watchOS 8; `ProductView` and `StoreView` from watchOS 10 | Apple documentation for each symbol |
| Background Assets lists no watchOS support; `NSBundleResourceRequest` (on-demand resources) is deprecated in watchOS 27 | [Background Assets](https://developer.apple.com/documentation/backgroundassets); [`NSBundleResourceRequest`](https://developer.apple.com/documentation/foundation/nsbundleresourcerequest) |
| App Store Connect lists 75 MB for watchOS apps, in the "Maximum uncompressed app size" column, with no executable size limit. It checks each watchOS variant after app thinning: error 90389 reads `The size of the watchOS variant at "/Payload/<App>.app" is 105MB, which exceeds the maximum allowable size of 75MB after app thinning` | [Maximum build file sizes](https://developer.apple.com/help/app-store-connect/reference/maximum-build-file-sizes); [Developer Forums thread 846893](https://developer.apple.com/forums/thread/846893) (September 2026) |
| Under Xcode 26.3 and 26.5, a bare watch-only archive is offered no App Store Connect distribution, and `xcodebuild -exportArchive` with `app-store-connect` rejects it. Apple DTS called this "likely a bug" in March 2026; the working route is a `watchapp2-container` with the watch app embedded in `Watch/`. Xcode 26.3's own Watch-only App template still makes that container, whose Info.plist Xcode marks `ITSWatchOnlyContainer` and `LSApplicationLaunchProhibited` | [Developer Forums thread 817223](https://developer.apple.com/forums/thread/817223); Xcode 26.3's `DarwinProductTypes.xcspec` |
| Guidelines 4.3(b), 4.2, and 3.1.1 | [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) |
| The largest Apple Watch display is 422 × 514 pixels at @2x, on Ultra 3 and Ultra 4 (49mm). Series 12 (46mm), Series 10 and 11 (46mm) are 416 × 496; Ultra and Ultra 2 are 410 × 502; SE 3 (44mm) is 368 × 448 | The simulator device types: `profile.plist` (`mainScreenWidth`, `mainScreenHeight`) in Xcode 26.3, and `capabilities.plist` (`main-screen-width`, `main-screen-height`) in Xcode 27.2 on the `xcode-27` image 20261123.0387.2, where a screenshot of each booted watchOS 27.2 simulator has the same size (#21) |
| GitHub hosts an `xcode-27` runner (macOS 27, Xcode 27.0 to 27.2 with 27.1 the default, watchOS 27.0 and 27.2 simulators, "Apple Watch Series 12 (46mm)") | [actions/runner-images](https://github.com/actions/runner-images) |
| Swift 6.4.3 is the current release | the official `swift` container image |
| Xcode 27 and Xcode 27.1 include Swift 6.4 and the watchOS 27 SDK, and require macOS Tahoe 26.6 or later. The release notes do not give the patch level | [Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes); [Xcode 27.1 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_1-release-notes) |
| The 1909 Waite–Smith artwork is in the public domain in the United States, and in the UK and EU since 2022 (Pamela Colman Smith died in 1951). U.S. Games Systems claims copyright in its 1971 edition and trademarks in "Rider-Waite" and "Rider" | [Wikipedia](https://en.wikipedia.org/wiki/Rider%E2%80%93Waite_Tarot); [sacred-texts copyright FAQ](https://sacred-texts.com/tarot/faq.htm); [Global Spiritual Studies](https://globalspiritualstudies.com/is-rider-waite-smith-public-domain/) |
| The Thoth deck's paintings are by Frieda Harris, who died in 1962, so they stay in copyright in the UK and EU until the end of 2032. Ordo Templi Orientis and AGM-Urania are credited as the rights holders | [Wikipedia](https://en.wikipedia.org/wiki/Thoth_Tarot); [Collection of Cards](https://www.collectionofcards.com/2019/03/13/tarot-copyright-essentials/); [In Search of Frieda Harris](https://research-information.bris.ac.uk/ws/portalfiles/portal/223752956/In_Search_of_Frieda_Harris_Final_Submission.pdf) |
| Scans of a Conver-model Tarot de Marseille held by the Bibliothèque nationale de France are on Wikimedia Commons, marked public domain. The library dates its copy 1809 to 1833; 1760 is the date of the engraved model | [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Jeu_de_tarot_%C3%A0_enseignes_italiennes_de_Marseille,_dit_%22tarot_Conver%22_-_jeu_de_cartes,_estampe_-_btv1b10520316w_%28038_of_132%29.jpg) |
| watchOS 26 runs on Series 6 to Series 11, SE (2nd generation), SE 3, and Ultra to Ultra 3. watchOS 27 runs on Series 9 or later, SE 3, and Ultra 2 or later; Series 6, 7 and 8, SE (2nd generation) and the first Ultra stop at 26.6.1. The oldest chips are the S6 in Series 6, and for watchOS 27 the S9 in Series 9 and Ultra 2. Apple does not compare their speeds, so the slowest watch is judged by its chip's age | Apple's [compatibility table](https://support.apple.com/en-us/118490), [watchOS page](https://www.apple.com/os/watchos/) and [comparison page](https://www.apple.com/watch/compare/?modelList=watch-series-8%2Cwatch-series-9%2Cwatch-se-3), read on 2026-12-28 (#59) |
| `performAccessibilityAudit` runs on watchOS 26.2, but it found only unlabelled buttons and buttons under about 20 points across; it missed every other planted fault (A11Y-5) | Planted faults audited on the 46 mm watchOS 26.2 simulator with Xcode 26.3, and the unlabelled buttons on the 40 mm one too (#57) |

Not confirmed, and assigned above: whether the zoom navigation transition draws as a zoom on a watchOS device or runtime later than 26.2 (it compiles from watchOS 11 but draws as a push on the 26.2 simulator, 6.3); on a watch, whether the draw control appears in all three places and a press opens the app and draws, with the app running and not, and what a press does while the watch is locked (7.6, #56); StoreKit's entitlement behaviour offline, which a check on a watch settles before release (IAP-3); whether the iOS container is still required under Xcode 27, which the owner confirms by a signed export before the first upload (REL-9, [#82](https://github.com/Geoffe-Ga/chrono-tarot/issues/82)); and the terms on which Gallica's scans may be reused commercially. The three rights positions above rest on secondary sources and are not legal advice: a lawyer should confirm them before launch.

## Appendix C: Glossary

| Term | Meaning |
| --- | --- |
| Position | One of the 78 slots every tarot deck fills, such as `major.00` |
| Deck pack | A directory holding one deck's manifest, art, and thumbnails |
| Base text | Card text shared by every deck unless a deck overrides it |
| Active deck | The owned deck used by Draw, Reference, intents, and widgets |
| Reveal | The animation between activating a draw and seeing the card |
| Journal | The private, on-watch record of draws and notes (Wrist Arcana's "history") |
| Card of the day | An optional draw limited to one per local day |
| Moon-phase stamp | The name and symbol of the moon's phase, shown on a card of the day |
| Provenance record | The part of a deck's manifest that says where its art came from and why it may be sold |
| Container | The empty iOS target the App Store requires around a watch-only app |
| Composition root | The one place where long-lived objects are created and connected |
