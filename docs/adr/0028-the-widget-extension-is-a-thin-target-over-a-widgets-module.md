# ADR-0028: The widget extension is a thin target over a Widgets module, and the intents live in AppShell

| | |
| --- | --- |
| **Status** | Accepted, amended by [ADR-0033](0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md): `Widgets` also imports `Journal` and `TarotCore`; the owner may revise it |
| **Date** | 2026-12-23 |
| **Decided by** | The implementer of #50, recorded for the owner. The App Group is the owner's ruling on #37 (2026-12-12) |

## Context

Issue #50 adds the widget extension the spec has planned since the start (docs/SPEC.md 5, 9.1, FR-SYS-4), with a stub card-of-the-day widget, and a stub "Draw a card" App Intent (FR-SYS-1). Both share the watch app's App Group, so later work can read the journal from them (ADR-0024). The spec names the extension's folder, `App/ChronoTarot Widgets/`, and the intent's, `AppShell/Intents/`, but not:

- **Which package module holds the widget's logic**, given that the module table (9.2) has none for it and that an extension has a far tighter memory budget than the app.
- **How the timeline is tested**, given that WidgetKit's `TimelineProvider.Context` cannot be made in a test, and the `Widget` protocol needs `init()`.
- **What the project check and the archive guard require of the new target**, so the iOS container stays empty and the extension stays offline.

## Decision

**A `Widgets` module.** ChronoTarotKit gains `Widgets`, which imports `DesignSystem` only, and a `Widgets` library product. It holds `CardOfTheDayTimeline` (the entry for a moment, and the reload at the next local midnight), `CardOfTheDayEntry`, `CardOfTheDayView`, `CardOfTheDayConfiguration` (the kind, the name and description, the view) and its own String Catalog. Its coverage threshold is 95%, the feature models' bar (QE-9). The extension links this product alone, never `AppShell`, so it carries no feature, deck or draw.

**A thin extension target.** `ChronoTarot Widgets` is a watchOS `app-extension` in `App/project.yml`, embedded in the watch app's `PlugIns/`, with the bundle identifier `$(CHRONOTAROT_BUNDLE_ID).watchkitapp.widgets`. Its sources are the `@main` `Widget`, which names the families (the families exist on watchOS alone, and the package also builds for the Mac host), and, under `Live/`, `LiveTimelineProvider`: the only code that reads the clock and the calendar for the widget (ARCH-6). XcodeGen writes its Info.plist, with the WidgetKit extension point, and its entitlements, with `$(CHRONOTAROT_APP_GROUP)`; `generate-project.sh --check` covers both.

**Tests without WidgetKit's context.** `CardOfTheDayTimeline` takes the moment and the calendar and decides everything, so its tests fix both, on days of 23, 24 and 25 hours and across zones. The view and the configuration are laid out on stub data, the configuration with a stub provider.

**The intents in AppShell.** `DrawCardIntent` lives in `AppShell/Intents/`, as the issue says: #51 will draw through the composition root's draw service, which AppShell owns. Xcode's App Intents metadata step writes the intent into the watch app's `Metadata.appintents` from the linked AppShell library, as a clean build shows, so neither the package nor the app declares an `AppIntentsPackage`: one would be a type nothing references, which `swiftlint analyze` refuses. The intent's title and answer are `LocalizedStringResource`s with AppShell's catalog as their bundle and the English as their default value.

**The checks.** `scripts/xcodeproj/check.py` expects four targets and fails if the extension is not a watchOS 26.0 app extension with its bundle identifier, links any package product but `Widgets` or any framework, names another extension point, or is not embedded in `PlugIns/`, or if either entitlement names any App Group but `$(CHRONOTAROT_APP_GROUP)`. The archive guard fails a Release whose watch app does not embed exactly that one extension, and any file in the watch app that names `Network.framework`, `WatchConnectivity.framework`, `NSURLSession` or `NSURLConnection` (non-negotiable 2).

## Options considered

- **The widget's logic in AppShell.** One module fewer, but the extension would link every feature, the deck library and SwiftData into a process with a small memory budget, and a later change to the app could reach the widget unseen.
- **The timeline provider in the package.** Its three methods take a `Context` a test cannot make, so they would be uncovered lines in a measured module. Kept in the extension as three one-line calls instead.
- **A `Widget` type in the package.** `Widget` needs `init()`, so the package's widget could not take a provider; the families are also unavailable on the Mac host the package's tests build for.
- **A byte scan for networking in the extension alone.** The whole watch app is scanned: the app's binary is as offline as the extension's, and a scan of both costs nothing more.

## Consequences

- SPEC 5, 9.2, 12.3, 12.4 and REL-10 record the target, the module, its threshold and the guard's new checks.
- The owner registers the App ID `com.creekmasons.ChronoTarot.watchkitapp.widgets`, with the App Group, in the developer account before the first signed build. Simulator builds and the unsigned archive need nothing.
- Shortcuts reads an intent's title from the app's metadata, which looks the key up in the app bundle's table; until an app-level catalog holds the keys, every language sees the English default. That is a localization follow-up, not a defect today: the app ships in English.
- #54 adds the card of the day to `CardOfTheDayEntry.Content`, the other accessory families and the journal read; #51 makes the intent draw.
