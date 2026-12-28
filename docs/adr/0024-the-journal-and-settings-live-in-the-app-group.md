# ADR-0024: The journal is a versioned SwiftData store in the App Group, and the settings move there with a one-time copy

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it; amended by [ADR-0033](0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md): the code names the App Group in Journal's `JournalLocation` |
| **Date** | 2026-12-12 |
| **Decided by** | The owner, on #37 (2026-12-12: the App Group is `group.com.creekmasons.ChronoTarot`), and on #29 through ADR-0020 (the settings move to the App Group with a one-time copy); the implementer of #37 (everything else below), recorded for the owner |

## Context

Issue #37 replaces the in-memory journal with the store the spec asks for: SwiftData, versioned from the first release, in an App Group container so the widget extension and intents can read it (docs/SPEC.md 5, 8.6, DATA-4). ADR-0020 put the settings in the standard defaults "for now" and gave #37 their move to the App Group's defaults, and ADR-0022 added the lists, which the move must carry too (#168).

The spec says what to store and where, but not:

- **Where in the container the file goes**, or how the app reaches the container.
- **How the schema's fields are stored.** Orientation and kind are Swift enums; SwiftData would store them as whatever their `Codable` form is.
- **How a store that cannot be opened is handled** before #42 builds its failure screens, given NFR-9 (never delete or reset the journal).
- **How the store is isolated** under Swift 6 strict concurrency (ARCH-7).
- **How UI tests stay independent** once the journal outlives a launch: one UI test counts the journal's entries (re: #146).
- **What the settings copy reads**, given that every UI test pins each setting in the argument domain (QE-8).
- **How the entitlement is set** without hand-editing a generated project (ADR-0010).

## Decision

**The store.**

- `Journal` holds `JournalSchemaV1`, a `VersionedSchema` with one `@Model`, `Entry`, holding every field of 8.6: `id` (unique), `drawnAt`, `timeZoneID`, `deckID`, `cardID`, `orientation`, `deckName`, `cardTitle`, `meaning`, `kind` and `note`. `JournalMigrationPlan` lists the schemas oldest first and has no stages yet. Both are internal to `Journal`, so no feature sees a SwiftData type (ARCH-2).
- Every field is a plain value. The card is its position identifier (`major.13`), and the orientation and kind are fixed names (`upright`, `reversed`, `ordinary`, `daily`) written in `JournalRecord`, never a Swift encoding, so renaming a case never changes what is on a wrist. A row with a name this version does not know is reported as `JournalError.unreadable`, and left where it is.
- `SwiftDataJournalStore` is a public `@ModelActor` actor that conforms to `JournalStore`. Each write uses a `ModelContext` of its own, dropped when the write returns, because neither `rollback()` nor `delete(_:)` takes a failed insert back from a context's later reads. Reads use the actor's context.
- `append` only adds. `id` is `@Attribute(.unique)`, which makes a SwiftData insert with an id already held an upsert that would write over the saved entry, so `append` checks the id first and refuses a duplicate with `JournalError.duplicate`, leaving the saved entry as it was. `InMemoryJournalStore` refuses it the same way, and one contract test runs against both. Changing an entry is never `append`: #40 (notes) and #54 (the daily card) add operations of their own.
- `entries()` lists oldest first by `drawnAt`, then by `id`, so the order is the same whichever store holds the entries. `InMemoryJournalStore` keeps the same order.
- The app's store is the file `Journal.store` in the App Group container's `Library/Application Support/`. Live/ finds the container with `containerURL(forSecurityApplicationGroupIdentifier:)` and passes the directory; the store makes the directory if it is missing. CloudKit is off (`cloudKitDatabase: .none`): the journal stays on the watch.
- If the container is missing or the store cannot be opened, the app runs on `UnavailableJournalStore`, which fails every read and write with `JournalError.unavailable`. That reaches the wearer through the paths that exist already: Draw says the card was not saved (FR-DRAW-4), and the Journal says it cannot be opened. The file is never touched. #42 decides how the app explains it and whether it retries.
- Tests use `SwiftDataJournalStore.inMemory()` for the store itself and for the composition root's end-to-end test, and `InMemoryJournalStore` elsewhere (QE-7). `CompositionRoot` now takes the journal as a parameter, like every other dependency (ARCH-5).
- Each entry records the zone it was drawn in, read from an injected `timeZone` closure on every draw, so a draw made after travel records the zone it was made in. Live/ passes `TimeZone.current`.

**UI tests.** A third Debug-only launch argument, `-ChronoTarotUITestInMemoryJournal`, makes the app keep its journal in memory for the launch. The tests that count or read the newest entry use it. It is compiled out of Release, and the archive guard fails a Release archive whose watch app holds its text, as it does for the other two (QE-8). `AppGroupUITests` launches without it, to prove the store on disk survives a relaunch on the simulator.

**The settings.**

- Live/ hands `DefaultsSettingsStore` the App Group's defaults, `UserDefaults(suiteName: "group.com.creekmasons.ChronoTarot")`. If that suite cannot be had, it falls back to the standard defaults.
- Before that, `SettingsMigration.copyOnce(from:domain:to:domain:)` copies every `Setting` and every `SettingList` the standard defaults store into the App Group's, then writes `settingsCopiedFromStandardDefaults` there so it never runs again. It never overwrites a value the App Group already holds, and never removes anything from the standard defaults.
- For the settings it reads each suite's persistent domain, never `object(forKey:)`. A UI test's `-reversals NO` sits in the argument domain, which `object(forKey:)` would see; copying it would store the pin for every later launch. The done marker is the exception: it is read with `object(forKey:)`, as the App Group's defaults answer it, since it decides only whether the copy runs.
- The App Group's defaults read the argument domain ahead of what they store, as the standard defaults do, so the UI tests' pins still win (QE-8, re: #126). `AppGroupUITests` proves it on the simulator: it turns reversals over through Settings, relaunches with the old value pinned, and finds the old value.

**The entitlement.** `App/project.yml` gives the watch app an `entitlements` block, so XcodeGen writes `App/Config/ChronoTarot Watch App.entitlements` and sets `CODE_SIGN_ENTITLEMENTS`. The group is `$(CHRONOTAROT_APP_GROUP)`, set in `Identity.xcconfig` as `group.$(CHRONOTAROT_BUNDLE_ID)`. `scripts/generate-project.sh --check` now fails when the entitlements file does not match `project.yml`, as it does for the project. The iOS container gets no entitlement: it holds no code and reads nothing (REL-9).

## Options considered

- **`ModelConfiguration(groupContainer: .identifier(...))`.** SwiftData would find the container itself. It was not chosen because what it does when the entitlement is missing is not documented, and the app must report that case, not guess at it. Passing a URL keeps the decision in Live/ and lets the tests open a store in a directory of their own.
- **Orientation and kind as `Codable` enums in the model.** Less code, but the stored form would follow Swift's encoding of the enum, and a predicate over them is awkward. Names written by hand are a contract the tests pin.
- **Ordering by insertion.** SwiftData has no insertion order; adding a sequence column would put a field in the model that 8.6 does not list. `drawnAt` and then `id` is total, and stable for #38's paging.
- **Deleting a store that cannot be opened, and starting again.** Wrist Arcana did this; NFR-9 forbids it.
- **Opening the App Group's defaults with no copy.** Simpler, but an upgrade would turn reversals off and lose the recently viewed cards.
- **Moving the values with `object(forKey:)`.** It would copy the UI tests' pins.
- **Hand-writing the entitlements file.** ADR-0010 makes `project.yml` the source of truth, and the check would not have seen the file.

## Consequences

- SPEC 5, 8.6, DATA-5, 9.3 and QE-8 record the store, the settings' place and the new launch argument. SPEC 5 and 15 no longer say the bundle identifiers are unconfirmed: the owner confirmed them on #13.
- `JournalEntry` carries every field of 8.6, and `LibraryDrawService` fills them: the deck's id and name, the card's meaning the way up it was drawn, the zone, and `kind: .ordinary`. #54 saves `.daily`; #40 writes `note`.
- The Journal row's VoiceOver label now reads the deck as well, as Draw reads the card (#171 item 1).
- A later schema is `JournalSchemaV2`, added to the plan with a stage from V1 and a test in `JournalMigrationTests`, which writes a store with V1 alone and opens it through the plan.
- Data protection on the store file (NFR-8) is #42's.
- The owner registers the App Group in the developer account before the first signed build. Simulator builds sign locally and need nothing; the archive guard builds unsigned (`CODE_SIGNING_ALLOWED=NO`) and processes no entitlements.
- The App Group's identifier is written twice: in `Identity.xcconfig` and in `CompositionRoot+Live.swift`. `scripts/xcodeproj/check.py` expands the setting and fails the gate, on Linux and on the Mac, when it is not the string the code opens; `AppGroupUITests` also fails if they drift apart on the simulator, because the journal would then be unavailable and the draw unsaved.
