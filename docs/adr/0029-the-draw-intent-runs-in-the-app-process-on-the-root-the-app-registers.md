# ADR-0029: The draw intent runs in the app's process, on the root the app registers

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-24 |
| **Decided by** | The implementer of #51, recorded for the owner |

## Context

Issue #51 makes the "Draw a card" App Intent draw, save and answer without opening the app (FR-SYS-1). Wrist Arcana's intent built a view model of its own and waited out its animation (docs/SPEC.md 2.3). ADR-0028 put the intent in `AppShell`; it did not say:

- **Which process runs it**, and whether the app's scene exists when it runs.
- **How it gets the draw service.** The app opens its journal once, in the composition root. SwiftData can crash when two containers are first opened at once (#209), and a second container beside the app's would not share its model actor.
- **What an open app shows** after an intent has drawn behind it, and what happens when the two draw at the same moment.

## Decision

**It runs in the app's process, in the background, with no scene needed.** The intent is compiled into the watch app and not into the widget extension, and it keeps the default `supportedModes`, `.background`. The app may therefore be started to run an intent and never show a scene, so nothing the intent needs is built in one.

The evidence is Apple's documentation and a run, both on 2026-12-24.

- [Creating your first app intent](https://developer.apple.com/documentation/appintents/creating-your-first-app-intent) says an intent in an app extension runs "in a separate process from the rest of your app", that `supportedModes` decides between foreground and background, and that "the system can run app intents soon after your app or app extension launches, so register dependent objects as soon as possible".
- On the watchOS 26.2 simulator, a throwaway build with an App Shortcut and three log lines ran the intent from the Shortcuts app, with ChronoTarot not running. The system started the app, which built its root and drew 0.5 s later in that process. Its first scene appeared 12 s later, in the same process, when the test opened the app, and the Journal listed the card. Shortcuts showed the answer and stayed in front throughout.

A test on the watch legs reads `supportedModes`.

**The app registers its one composition root's draws as it starts.** `ChronoTarotApp.init()` builds `CompositionRoot.live()` and calls `registerIntents(with: .shared)`, which hands `AppDependencyManager` the root's `IntentDraws`. `DrawCardIntent` reads it through `@Dependency`, and Apple documents that the system "can't run the app intent until the specified object is available". `IntentDraws` holds the root's `CardDrawing` service: the same generator, deck library, settings and journal store as Draw, and no clock and no view model. No code on the intent's path opens a journal container.

**An open app's Journal reloads; Draw stays as it was.** `IntentDraws` counts the draws it saved, and `JournalReload`, the key of the root view's load task, includes the count. Draw's own model is not told, so the card, note and draw control on screen do not change under the wearer. In the same simulator run, an app left open on the Journal behind Shortcuts listed the new card when it came back.

**Draws at the same moment are both saved.** The draw service is an actor that chooses each card without a suspension, gives each draw an id of its own, and saves through a store that is an actor too. Nothing refuses a second draw: FR-DRAW-7 ignores a second tap on Draw, and an intent is not one.

**The answer says what happened.** It names the card as VoiceOver does (docs/SPEC.md 8.5), then its orientation and that orientation's meaning, as the deck holds it. A card that was not saved says so before the meaning, which may be long; a journal that would not open is given as the reason, with the Journal's own assurance that it has not been changed (ADR-0027). A deck that will not load is said to be why no card was drawn. Each is an answer rather than a thrown error, because App Intents words a thrown error for itself.

## Options considered

- **`@Dependency`, registered in the app's initializer (chosen).** Apple's documented way, with nothing global of our own, and the system holds the intent until the services exist.
- **The intent builds its own `CompositionRoot.live()`.** Simple, and it opens a second journal container beside the app's.
- **A static `shared` root.** The `no_singletons` lint rule and ARCH-5 forbid it.
- **Registering the root from a view's task.** There may be no scene when the intent runs.
- **An App Intents extension.** Another process, with its own container over the same file, its own copy of the decks to load, and no way to tell an open Journal to reload.
- **Reloading the Journal whenever the app becomes active.** It would also work, but reads the journal on every raise of the wrist, and would miss an intent that runs while the app is in front.

## Consequences

- The app's root is a constant made in `init()`, no longer a `@State` whose initial value is evaluated where SwiftUI chooses.
- An intent that starts the app also opens the journal and the settings, as any launch does. The decks load on the first draw.
- App Intents fills in a dependency only in its own perform flow, which a test can start only for an intent that returns a value. So one test runs a test intent through that flow, to prove the registration, and the others set the dependency on `DrawCardIntent` themselves. App Intents keeps a dependency set by hand in the manager, not in the intent, so each test gives its intent a manager of its own. A test pins the app's initializer from its source.
- Later intents (#52, #56) use the same registration. If one ever runs in the widget extension, this decision has to be made again for that process.
- Siri itself, and a watch locked on the wrist, need a device to check.
