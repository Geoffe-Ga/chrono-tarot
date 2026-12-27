# ADR-0036: The StoreKit tests run in a host app of their own

| | |
| --- | --- |
| **Status** | Accepted; the owner has not ruled on it and may reverse it |
| **Date** | 2026-12-27 |
| **Decided by** | The coordinating session, on the study for #46, under the owner's standing instruction and recorded for the owner |

## Context

IAP-10 asks for StoreKit tests of a purchase, a cancel, a pending purchase, a failure, a restore and a refund. Apple's `StoreKitTest` framework gives a test its own store, `SKTestSession`, which reads a `.storekit` file. Where the tests run decides what works. Tried with Xcode 26.3 on a watchOS 26.2 simulator, except the first row:

| Where the tests run | What happens |
| --- | --- |
| `swift test` on the Mac host | Every StoreKit call throws `StoreKitError.unknown` |
| The package's tests on the simulator, which have no host app | Products load, but a purchase that should succeed throws `unknown` |
| An app whose identifier ends in `.watchkitapp`, as ChronoTarot's does | Purchases succeed, but approvals never arrive, simulated errors are ignored, and a bought deck is still owned in the next run |
| A watch app with any other identifier | Everything works |

In the third case StoreKit's own log says "a companion bundle ID is expected. Will attempt to form companion bundle ID". It takes the app for the companion of an iPhone app that is not there.

A second problem is a header. `import StoreKitTest` reads Apple's `SKTestTransaction.h`, which uses `SKPaymentTransactionState`, a type Apple has deprecated. Warnings are errors here (QE-2), so the import does not build.

## Decision

**Two targets that never ship.** `StoreTestHost` is an empty watch app, `com.creekmasons.ChronoTarot.storetests`. `StoreKitTests` is Swift Testing, hosted in it. SPEC 5's list of targets describes what ships, and now says so.

**Their own scheme.** `StoreKitTests` builds both for testing only. No target or scheme of the app may name, hold or depend on either.

**`App/Products.storekit`** sells the premium packs' products and nothing else. It is a resource of `StoreKitTests` alone.

**Each CI leg builds them with its own Xcode**, as ADR-0017 does for the package's Swift Testing tests: `scripts/test-watch.sh 26 --store-tests` and `27 --store-tests`. A run in which no test ran fails.

**One Swift flag, on `StoreKitTests` alone:** `OTHER_SWIFT_FLAGS = -Fsystem $(SDKROOT)/Developer/Library/Frameworks`. It names Apple's folder of test frameworks as a system folder, so the compiler does not report warnings from Apple's headers in it. It turns off no warning in our own code.

**What the first tests cover is StoreKit itself**, not ChronoTarot: a purchase, a pending one that is approved, a refusal, no connection, and a clean start after an earlier run. The app's purchase code (the rest of #46) relies on these facts, and these tests say when one changes.

**The checks:**

- `scripts/xcodeproj/check.py` expects six targets by type and name, the host's identifier, the scheme's shape, the flag's exact value, and products that match the premium packs' manifests.
- The archive guard fails an archive that holds a `.storekit` file anywhere.
- `scripts/strict-build.sh` builds the scheme too, so the strict flags and `swiftlint analyze` cover both targets.

## Options considered

- **Host the tests in the real watch app, or buy in a UI test.** No new target, but it is the third row of the table: pending, failure and offline would have no StoreKit test, and other UI tests would find the deck already owned.
- **A scripted store alone, under `swift test`.** Fast, and #46 has one too, for the app's own logic. It cannot show that StoreKit does what the script says.
- **`-Xcc -Wno-deprecated-declarations`.** It also builds, but it turns a warning off, and the project suppresses none.
- **A plain build setting instead of the flag.** None of those tried works, on the test target alone:

| Setting | Result |
| --- | --- |
| None | fails on the header |
| `GCC_WARN_ABOUT_DEPRECATED_FUNCTIONS = NO` | fails the same way |
| `SYSTEM_FRAMEWORK_SEARCH_PATHS` with Apple's folder | fails: Xcode also passes the folder as an ordinary one |
| The same, with `ENABLE_TESTING_SEARCH_PATHS = NO` | fails: Xcode still passes it |
| `SWIFT_ENABLE_EXPLICIT_MODULES = NO` | fails on the header |
| `GCC_TREAT_WARNINGS_AS_ERRORS = NO` | fails on the header |
| `SWIFT_TREAT_WARNINGS_AS_ERRORS = NO` (tried in the study, for all targets) | builds, but loosens our own code |

## Consequences

- `Transaction.updates` starts listening when its iterator is made. An approval that arrives before that is not delivered to the running process, so whatever follows it must make the iterator before anything that can cause an update.
- `SKTestSession`'s store belongs to the simulator, not to the test. What a run buys is still owned in the next one until it is cleared, so every test opens the store through `TestStore`, which clears it.
- Adding a premium pack means adding its product to `App/Products.storekit`; the project check fails until both are there.
- These tests do not show what a real watch, the sandbox or the App Store does.
- If Apple fixes the header, the flag and its exception in `check.py` go.
