# ADR-0020: Settings live in their own module, in the standard defaults for now

| | |
| --- | --- |
| **Status** | Accepted; amended by ADR-0022 and ADR-0024, and by the owner's feedback on where the gear sits (#281) |
| **Date** | 2026-12-11 |
| **Decided by** | The owner, on #29 (2026-12-09: a new Settings module, `UserDefaults.standard` behind a `SettingsStore` protocol, quick reveal skips the whole reveal, a reversed card is turned and labelled, a gear on Draw opens Settings as a sheet, and the swipe hint stays retired across launches); the implementer of #29 (the module's shape, where the reversals are read, and how UI tests keep settings from leaking) |

## Context

Issue #29 adds the first settings: reversals (FR-DRAW-3) and quick reveal (UX-1), both off by default (FR-SET-1). DATA-5 asks for small values in the App Group's defaults behind a typed wrapper, and later work adds more of them: the active deck (#43) and recently viewed cards (FR-REF-6).

Four questions had no answer in the spec:

- **Where the wrapper lives.** The draw service has to read reversals, so that the interface and, later, intents draw the same way (docs/SPEC.md 2.3, ADR-0003). Draw has to read quick reveal. The Settings screen has to write both. No existing module is imported by all three. AppShell is, but it is unmeasured (QE-9), and features cannot import it.
- **Which defaults.** No App Group exists yet. Its identifier comes from the bundle identifiers, which the owner has not confirmed (docs/SPEC.md 15).
- **Where Settings is shown.** SPEC 6.1 says a toolbar button on Draw opens Decks and Settings. DecksFeature is the area that owns them, and Draw cannot import it (ARCH-1).
- **How a UI test avoids a setting left over from an earlier run.** The defaults outlive the app on a simulator, and QE-8 forbids a seed hook.

## Decision

- **A `Settings` module**, Foundation only, in the services layer of docs/SPEC.md 9.2. It holds:
  - `Setting`, an enum of the values kept, whose raw values are the keys in the defaults: `reversals`, `quickReveal`, and `swipeHintRetired`. Every setting is off until it is turned on, so a first launch needs no registered defaults.
  - `SettingsStore`, a `Sendable` protocol that reads and writes one setting at a time (`isOn(_:)`, `set(_:to:)`). Two screens that change different settings never overwrite each other's.
  - `DefaultsSettingsStore`, an actor over `UserDefaults`. Being an actor, it never passes the defaults across an isolation boundary, and it needs no `@unchecked Sendable`. It takes the defaults it uses as an input, `init(defaults:)`, and never chooses them itself. Its tests each use a uniquely named suite and remove it afterwards, because `UserDefaults` has no in-memory form, and none touches the standard defaults, which belong to the host running the tests (#129).
  - `InMemorySettingsStore`, an actor that every other test uses (QE-7).

  It is measured at 95%, like the other services.
- **The standard defaults for now.** `CompositionRoot.live()`, in Live/, builds `DefaultsSettingsStore(defaults: .standard)`. Live/ is the only place that chooses the defaults, and the `no_standard_defaults` lint rule enforces this: `UserDefaults.standard`, `UserDefaults()` and `@AppStorage` are rejected anywhere else, tests included (#126). As with the generator and the clock (ARCH-6), that one line of wiring is not unit-tested. Per the owner's ruling, #37 moves the settings into the App Group suite with a one-time migration: it copies each `Setting` from the standard defaults into the App Group's suite, once, then reads only the App Group's. #37 owns that migration and its test; #29 builds nothing for it.
- **The draw service reads reversals on every draw.** Callers never pass reversals in, so an intent cannot forget them. `DrawEngine.draw(reversals:using:)` chooses the card first and then, only with reversals on, the orientation from one more value of the same generator (RNG-3). `CardDraw` and `JournalEntry` carry the orientation, so the journal saves the card the way it was shown (docs/SPEC.md 8.6).
- **Draw reads quick reveal once per draw**, before the service draws. With it on, the card goes straight to the revealed phase and nothing waits on the clock. A change made in Settings applies from the next draw and never to a card on show.
- **The swipe hint is a setting too.** Putting a revealed card away, whether by a swipe or by VoiceOver's Back to Draw action, retires it (re: #121). Draw writes that down from a view task keyed on the flag (ARCH-8), and reads it on every draw. The read can only raise the flag, so a draw that reads the store before the write cannot bring the hint back.
- **The Settings screen is DecksFeature's.** `SettingsModel` and `SettingsView` live there, beside the decks that #43 adds. The screen writes only what the wearer changes, one setting at a time: it reloads each time it appears, with its toggles disabled until the load ends, and neither the load nor the reopen writes anything back, so another writer's newer value survives (#125). `DrawView` takes the screen as a generic `@ViewBuilder` parameter, and `RootView` supplies it, so Draw never imports DecksFeature (ARCH-1) and nothing is erased to `AnyView`. `DrawDestination.settings` is the sheet's value (ARCH-11).
- **The gear is an inline button**, in a trailing row of its own above Draw's screen, not a toolbar item. It shows at the draw control and on the deck-failure screen, and the row is gone while the card is shown at full height. Card detail's Done is inline for the same reason: watchOS wraps a toolbar item in nested elements that each take its identifier. A toolbar would also need a `NavigationStack` around Draw, whose bar would take height from the card. The gear has a row of its own because, as an overlay, it covered the failure heading. Amended for #281: the owner asked for the gear at the top left, level with the clock, where it takes no height from the page. It is still not a toolbar item, for the reasons above, and there it covers nothing (docs/SPEC.md 15).
- **UI tests pin the settings off with launch arguments.** `-reversals NO -quickReveal NO -swipeHintRetired NO` go into `UserDefaults`' argument domain, which is read ahead of anything stored. A UI test therefore never sees a setting changed by hand or by an earlier run. The app needs no hook for this, so there is nothing for the archive guard to look for.

## Options considered

- **A Settings module in the services layer (chosen).** The draw service, Draw and DecksFeature each import it as a service protocol, and it has a coverage threshold. #43 and FR-REF-6 add their values to the same enum.
- **A wrapper in AppShell, with closures handed to the features.** Fewer files, but the wrapper would go unmeasured, and the draw service could not read reversals without a closure for every value. The intent path would have to remember to pass reversals in, which is the defect SPEC 2.3 records from Wrist Arcana.
- **One settings struct, saved whole.** Simpler to read, but Settings and Draw each hold a copy, and whichever saves last would undo the other's change to the swipe hint.
- **A Debug-only launch hook that selects the in-memory store for UI tests,** like `-ChronoTarotUITestHoldReveal`. It works, but it adds a hook for the archive guard to police. The argument domain does the same job with no app code.
- **The gear as a toolbar item in a `NavigationStack`.** This matches SPEC 6.1's wording, and the toolbar would adopt glass by itself (DS-2). It was rejected for the identifier problem and the lost card height described above. #28's glass orb can revisit it.

## Consequences

- SPEC 9.2 gains a `Settings` row, and the services in 12.3 include it. 6.1 says a gear opens Settings in a sheet. DATA-5 still says App Group, and this ADR records why the standard defaults are used until #37 moves the settings there with a one-time migration.
- `LibraryDrawService`, `DrawModel` and `CompositionRoot` take a `SettingsStore`. Every test builds one, normally `InMemorySettingsStore()`.
- The keys in the defaults are now a contract with the UI tests, through `XCUIApplication.settingsOff`. Renaming or adding a case of `Setting` means changing that list too, and the gate enforces it: `scripts/ci/settings_pins.py`, run by `scripts/check-all.sh`, fails when a case is unpinned, a pin names no case, or a pin is not `NO` (#124).
- Reversed cards are shown turned 180 degrees. The half turn is part of the reveal: it runs on the same angle as the turn over, so the card lies reversed exactly when the turn ends, within `Motion.reveal`, and a tap that skips lands on the reversed card with no further motion. With Reduce Motion on, or with quick reveal, the card lies reversed from the first frame. A "Reversed" label sits on the name line: under the name in card detail, and at the foot of the card on the reveal, which shows no name (owner ruling 3). VoiceOver reads the card as its name, orientation and deck (A11Y-1).
- #30 decides whether quick reveal plays the reveal haptic, and #28 whether it skips the orb's morph. Both should read the same setting.
