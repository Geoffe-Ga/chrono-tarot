# ADR-0027: Protect the journal until first unlock, and run without a store that will not open

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-15 |
| **Decided by** | The implementer of #42, recorded for the owner |

## Context

Issue #42 closes the journal's failure cases. Four requirements meet in it.

1. **NFR-8.** The journal store uses data protection. SwiftData's `ModelConfiguration` has no option for it, so the store's files must be given a protection class by the app.
2. **NFR-9.** The app never deletes or resets the journal. If the store cannot be opened, the app says so, keeps the file, and still offers Reference and unsaved draws. Wrist Arcana stopped with `fatalError` and deleted the database on a failed migration (docs/SPEC.md 2.3).
3. **FR-JRN-9.** Every write reports failure. Before #42 the reports were in place for every write, but a journal that would not open read the same as one that opened and then failed a read: "The journal could not be opened" for both.
4. **The App Group.** The widget and intents of later releases read the same store (docs/SPEC.md 5, ADR-0024), and they run while the watch is locked on the wrist.

The review of PR #176 also asked for a decision: `entries()` throws `JournalError.unreadable` when any row names a card, orientation or kind this version does not know, so one such row hides every entry.

## Decision

- **Protection class: complete until first user authentication.** `SwiftDataJournalStore.onDisk(in:)` gives its directory `FileProtectionType.completeUntilFirstUserAuthentication` before it opens the store, so every file SQLite makes there starts protected, and gives the store file, its `-wal` and its `-shm` the same class once the store has opened. A failure to protect is reported as the store failing to open. The class is `SwiftDataJournalStore.fileProtection`. `JournalFileProtectionTests` and `JournalProtectionRefusalTests` check it without the file system, through the internal `onDisk(in:protect:)`. The first records each protection the store asks for: what it protects, with which class, and in what order. The second makes a protection throw and checks that the store reports itself unopenable with its bytes unchanged. A class read back from disk cannot be tested reliably: the watchOS simulator records none, and a CI Mac refuses `.complete` with `EINVAL`. A whole-line source pin checks the one thing a recorder cannot see: the app's own `protect` gives the class through `FileManager.setAttributes` with `.protectionKey`.
- **A store that will not open is its own error.** `JournalError.unopenable` is thrown when SwiftData cannot open the store, or its directory cannot be made or protected; `.unavailable` is left for a read or write to a store that opened. `UnavailableJournalStore`, which the app runs on when the App Group container is missing or the store will not open, throws `.unopenable` on every use.
- **Degraded mode is the ordinary app on that journal.** `CompositionRoot.journal(inContainer:)` opens the store, or hands back `UnavailableJournalStore`. Nothing else changes: Draw shows each card with its not-saved line, Reference reads only the decks, and the Journal says "Your journal couldn't be opened. It hasn't been changed." (`JournalCopy.unopenable`). Nothing deletes, moves, resets or rewrites the file, and the next launch opens the same file again.
- **Failed writes play the failure haptic** (UX-5): a draw not saved (`DrawModel.unsavedDraws`), and a delete or the count before Delete All (`JournalModel.writeFailures`), as a failed note already did.
- **One unreadable row still fails the read.** The store does not skip rows it cannot read. A row this version cannot read can only have been written by a later version, and watchOS installs no older build over a newer one, so the case needs a wearer who restored a newer journal onto an older app. Showing the rest would mean a second result type through `JournalStore`, every page and the Journal's paging, for that case. The row is kept and reported, never deleted (NFR-9), and the decision can be revisited if a version is ever shipped that a downgrade can reach.
- **Migrations are tested against a stored file.** `Packages/ChronoTarotKit/Tests/JournalTests/Fixtures/JournalV1/Journal.store` is a store written by schema version 1, its hash pinned. docs/journal-migrations.md is the template for version 2.

## Options considered

- **`FileProtectionType.complete`.** Stronger: the file is unreadable whenever the watch is locked. But the widget and intents read the journal while the watch is locked on the wrist, and SQLite cannot open its `-wal` and `-shm` files then, so a widget refresh would fail as an unopenable store.
- **`completeUnlessOpen`.** Lets an open file be written while locked, but SQLite opens its log and index again later, which the class refuses while locked.
- **Leaving the system default.** The default on watchOS is the same class, but NFR-8 asks the store to use protection, and a default is not something a test or a reader can see the store choose.
- **A banner on Draw saying the journal could not be opened.** The wearer would learn at launch rather than on opening the Journal. Draw already says each card was not saved, and announces it; a second line there would crowd the card on a small screen. The Journal is where the journal's state is shown.
- **Recovery or repair tools.** Out of scope for #42, by its scope fence: keeping the file is the requirement.

## Consequences

- Draws while the store will not open are shown and said not to be saved, and are not kept anywhere.
- A future schema gets a fixture of its own as it ships, and the version 1 fixture is never written again.
- If the widget or an intent ever writes the journal while the watch is locked before first unlock, it fails as unopenable, which is reported, not lost silently.
