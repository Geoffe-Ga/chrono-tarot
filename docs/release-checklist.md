# Release checklist

What a person checks before each release, because no automated check can.

## Purchases

No automated test covers real StoreKit on watchOS 27, because Apple's test store does not work on its simulators ([#253](https://github.com/Geoffe-Ga/chrono-tarot/issues/253), [ADR-0036](adr/0036-storekit-tests-run-in-a-host-app-of-their-own.md)). There, a purchase that is finished and an approved Ask to Buy were the two tests that failed even with the best setup.

On a real watch with watchOS 27, in the sandbox:

- [ ] Buy a deck. It shows as owned.
- [ ] Close the app and open it again. The deck is still owned.
- [ ] Ask to buy a deck and approve the request. The deck becomes owned.
- [ ] Tap Restore Purchases in Settings. The App Store may ask for the password. The app says the purchases are restored, and the deck is still owned.
- [ ] Tap it again and cancel the prompt, if there is one. The deck is still owned.
- [ ] With an account that has bought nothing, tap it. The app says that none were found.

### Offline: this blocks the release

The app relies on StoreKit's own record on the watch and keeps no copy ([ADR-0039](adr/0039-storekits-record-on-the-watch-is-the-ownership-cache.md), IAP-3). Apple does not say that it answers offline, and no automated test can show it. **If an owned deck is ever locked in these steps before the refund, do not release.** Build the stored copy that ADR-0039 describes, then start again.

Switch the paired iPhone off or leave it out of range, so the watch cannot use its connection. Write down the watch model, the watchOS version and the date.

- [ ] Buy a deck in the sandbox, tap Use This Deck, and close the app.
- [ ] Turn on Airplane Mode, and check that Wi-Fi is off too. Open the app. Draw and Reference use the deck, and no notice appears.
- [ ] Close the app, restart the watch still in Airplane Mode, and open the app. The same holds.
- [ ] Leave the watch in Airplane Mode overnight, then open the app. The same holds.
- [ ] Still offline, tap Restore Purchases. The app says that it could not restore, and the deck stays owned.
- [ ] Refund the deck while the app is closed. Connect, then open the app. The free deck is in use, and "Deck no longer available" appears once: tap OK, close the app and open it again, and it does not come back.
- [ ] Buy the deck again, delete the app and install it again. Write down what the first launch shows online, and what it shows offline.

## Performance

On the slowest watch you can get, with a Release build, take the three numbers as [docs/performance.md](performance.md) says, and add them to its table of results. A number from the simulator does not count.

- [ ] **Launch (NFR-1).** The first frame of Draw shows within 1 second.
- [ ] **Choosing a card (NFR-2).** "ChooseCard" takes under 10 ms.
- [ ] **Frames (NFR-3).** The gradient, the morph and the turn have no hitches, and Reference scrolls without one.

## About

- [ ] Read the privacy statement in Settings, About. Every sentence is still true of this version (NFR-5, REL-4).
- [ ] Every deck in the app is credited, and each credit names the work and where its scans came from (REL-6).

## Privacy

On a real watch, with an entry that has a note (NFR-8). A UI test cannot open the app switcher.

- [ ] Open the Journal on the entry's row, then double-press the Digital Crown. In the app switcher a grey bar stands where the note was. Go back to the app: the note reads again.
- [ ] The same holds for the entry's detail, for a drawn card's detail, and for the note editor.
- [ ] Open the entry's detail and lower your wrist, with Always On on. The note is hidden.

## Accessibility

The UI tests run the system's accessibility audit on every screen they reach (A11Y-5; `XCTestCase+Audit.swift` says which test audits which screen). On watchOS 26.2 the audit finds only two kinds of fault: a button with neither label nor value, and a button under about 20 points across. It found nothing when a control with a value and no label, low contrast, fixed-size text, clipped text, text hidden from VoiceOver, and wrong traits were planted (#57). It also misses whatever is off screen, and in a scrolling screen a control that lies wholly in the safe area at its foot. The checks below cover what it misses.

Go through these screens, scrolling each to its end:

- Draw: at rest, a revealed card, a revealed reversed card, the scroll hint (leave a card alone for 8 seconds), card detail, its art at full width, the note editor, and the deck-failure screen
- Settings, its decks and About
- Reference: the groups, a group's cards, search, and a card, upright and flipped
- Journal: the list, choosing entries, an entry, its delete question, and the empty state
- The card-of-the-day widget, in each family

On each screen, check:

- [ ] **VoiceOver (A11Y-1).** Every control and image has a spoken label that says what it is or does, toggles and the card's Flip button included. A drawn card reads as name, orientation, and deck. Nothing visible is skipped, and nothing is read twice.
- [ ] **Text size (A11Y-2).** At the largest accessibility size (AX5), on the smallest and the largest watch, all text grows, and no meaning is cut off or ends in an ellipsis once scrolled.
- [ ] **Contrast (A11Y-3).** Text over art or glass reaches 4.5:1, measured from a screenshot, with Increase Contrast off and on, and with each deck active. Include the keyword chips, Buy, Restore Purchases, Flip, and the buttons in Draw's card detail over a light card. Unit tests prove the ratios on the deck's colours, on the scrim over white art and on a sheet's ground, but not on the system's glass ([ADR-0040](adr/0040-the-interface-colours-are-derived-from-the-decks-theme.md)).
- [ ] **Deck colours (DS-6).** With each deck active, delete buttons are red and warnings are orange. Choosing another deck in Settings changes the toggles at once.
- [ ] **Colour (A11Y-4).** With the Grayscale colour filter on, nothing is lost. A reversed card still says so.
- [ ] **Traits.** VoiceOver calls each button a button and each heading a heading, and calls nothing else either.
