# ChronoTarot

**Tarot for your wrist, and only your wrist.**

ChronoTarot is an Apple Watch app. There is no iPhone app, no companion app, no account, and no server. You install it on the watch, and everything it does happens on the watch, with or without a connection.

It does two things, each in a few seconds:

- **Look up a card.** You are reading with a physical deck and want the meaning of the card in your hand. Raise your wrist, find the card, read its upright and reversed meanings and keywords.
- **Draw a card.** You have no deck with you. ChronoTarot draws one using the watch's cryptographically secure random number generator, shows it, and keeps it in a private journal on the watch.

## What it is not

- **Not a phone app with a watch extension.** Nothing to install on an iPhone and nothing to pair.
- **Not online.** Card art, meanings, and your journal are on the watch. The app makes no network requests of its own. The single exception is buying an optional deck, which goes through Apple's in-app purchase.
- **Not a data collector.** No analytics, no tracking, no sign-in. Your draws and notes never leave the watch.

## The design

Three areas sit side by side, and the wearer swipes between them. Draw is in the middle and is where the app opens.

- **Reference** lists the active deck's Major Arcana and four suits. Each card has a detail page with its art, upright and reversed meanings, and keywords. Search finds a card by name, number, or keyword.
- **Draw** draws one card, turns it over at full height, and saves it to the journal. A tap or a Double Tap draws. Card detail adds a note.
- **Journal** lists every saved draw, newest first and grouped by day. Each entry keeps the card's name, meaning, and orientation as they were when it was drawn. Notes can be edited, and entries can be deleted.

A gear on Draw opens **Decks and Settings**. Settings holds reversals and quick reveal, both off until turned on. Around the app, a card of the day, complications, a Smart Stack widget, a control for Control Center and the Action button, and App Intents for Siri and Shortcuts use the same draw and the same journal.

The specification, [`docs/SPEC.md`](docs/SPEC.md), is the full design and the source of truth.

## What the code does

The app is a thin watchOS target over one local Swift package, `Packages/ChronoTarotKit`, split into the modules the specification lays out. What runs:

- **Paging.** The app opens on Draw, between the Reference and Journal pages. The Reference page is a placeholder.
- **Drawing.** Tapping the draw control, or a Double Tap, draws a card with the system's secure random number generator.
  - The card turns over in place. Quick reveal shows it at once, and with Reduce Motion on the back cross-fades into the face.
  - With reversals on, a card is upright or reversed with equal odds.
  - Haptics mark the draw and the reveal.
- **Card detail.** Tapping the revealed card, or its info button, opens card detail: the card's name, orientation, deck, meaning, and keywords.
- **Drawing again.** A Double Tap on a revealed card draws again.
- **Failures.** A deck that fails to load shows an explanation and a Retry button. A draw that could not be saved is still shown, with a notice that it was not saved.
- **Always On.** The background stops drifting, a reveal under way completes at once, and the card on show stays on show.
- **Saving.** Each draw is saved before its reveal finishes. The Journal page lists saved draws, newest first, and reloads when a draw is saved. The journal store the app runs on keeps entries in memory, for the life of the process.
- **Settings.** The gear opens Settings, whose reversals and quick reveal switches are kept between launches.
- **Decks.** Deck packs are read from the app bundle. Debug builds bundle a development deck, and a second one that stands in for a deck to buy.

## Documentation

| What | Where |
| --- | --- |
| Product and technical specification | [`docs/SPEC.md`](docs/SPEC.md) |
| Decisions and the reasons for them | [`docs/adr/`](docs/adr/README.md) |
| Lint standards and the reasons behind them | [`docs/linting.md`](docs/linting.md) |
| Guidance for AI agents working here | [`CLAUDE.md`](CLAUDE.md) |
| Development skills (imported from well-worn-tools) | [`.claude/skills/`](.claude/skills/) |

ChronoTarot is a from-scratch rewrite of [Wrist Arcana](https://github.com/Geoffe-Ga/wrist-arcana). It keeps that app's offline-first design, its features, and its flow, and replaces all of its code.

## Platform

- watchOS 26 and later, built with the watchOS 27 SDK, in Swift 6 language mode
- SwiftUI with Liquid Glass
- Apple Watch only

The App Store requires a watch-only app to ship inside a small iOS "container" target. That container holds no code and no interface. It is packaging, not a companion app.

## Developing

```bash
scripts/bootstrap.sh    # once per clone: virtualenv, git hooks, pinned lint tools
scripts/check-all.sh    # every check, exactly as CI runs it
```

Requirements: Python 3.13 exactly (the deck tool pins its Unicode version; see docs/linting.md, "Deck packs"), and either macOS or Linux with Docker (SwiftLint needs a Swift toolchain, and on Linux the scripts get it from a pinned container image). Building the app needs a Mac with Xcode.

### Opening and building

The app is a thin target over a local Swift package:

| What | Where |
| --- | --- |
| The Xcode project (generated; do not edit by hand) | `App/ChronoTarot.xcodeproj` |
| What it is generated from | `App/project.yml` |
| The app's entry point and assets | `App/ChronoTarot Watch App/` |
| Everything else: the modules and their tests | `Packages/ChronoTarotKit/` |
| The bundle identifiers, set once | `App/Config/Identity.xcconfig` |
| The strict compiler settings (the package sets them in `Package.swift`) | `App/Config/Compiler.xcconfig` |

Open `App/ChronoTarot.xcodeproj` and use the **ChronoTarot Watch App** scheme. It never builds the iOS container target, which exists only because the App Store requires one for a watch-only app. The other scheme, **ChronoTarot**, only archives that container with the watch app embedded: `scripts/archive-guard.sh` archives it unsigned and checks the result, and it is the scheme to archive for submission.

From the terminal:

```bash
swift test --package-path Packages/ChronoTarotKit   # the package's tests, on the Mac, no simulator
scripts/watch-sim.sh device build launch            # build, install and launch on a watchOS 26 simulator
scripts/watch-sim.sh --os 27 device build launch    # the same on watchOS 27 (needs Xcode 27)
scripts/test-watch.sh 26                            # build and run the UI tests and the package's tests on watchOS 26
scripts/watch-sim.sh build-for-testing              # build the tests once, for any watchOS simulator
scripts/test-watch.sh 26 --without-building         # run the UI test from those products on watchOS 26, as CI does
scripts/test-watch.sh 26 --package-tests            # build and run the package's tests on watchOS 26 with Xcode 26, as CI does
scripts/test-package.sh                             # the package's tests, then the per-module coverage thresholds
scripts/strict-build.sh                             # clean build: no warnings, strict flags, swiftlint analyze
scripts/watch-sim.sh clean                          # delete what the build left in .build/, and this checkout's simulators
```

To build with `xcodebuild` directly, name the scheme and a simulator destination, for example:

```bash
xcodebuild build -project App/ChronoTarot.xcodeproj -scheme "ChronoTarot Watch App" \
  -destination "platform=watchOS Simulator,id=<device id>"
```

`scripts/watch-sim.sh device` prints the destination of this checkout's watchOS 26 simulator, by its device id. The simulator is named for the checkout's directory and a hash of its path, `ChronoTarot Watch 26 (<directory> <hash>)`, and `WATCH_SIM_DEVICE_NAME` (which must start with `ChronoTarot Watch` and a space, and not be a name from before #114) names it outright, so gates in checkouts at different paths can run at once without sharing a simulator. Two runs in one checkout still share it; see [Running gates in parallel](docs/linting.md#running-gates-in-parallel). Address the simulator by id rather than by name: a Mac that had a simulator of that name on another runtime before the pin has two of that name, and simctl and xcodebuild can then pick different ones (#89). Before `xcodebuild test`, boot the simulator and wait for it to finish booting with `xcrun simctl bootstatus <device id> -b`, as `scripts/watch-sim.sh` does. If xcodebuild boots a new simulator itself, it can launch the test runner before the boot has finished, and the launch fails with "Unknown application display identifier" (#85).

To change a compiler setting, edit `App/Config/Compiler.xcconfig` and the `strict` settings in `Package.swift` together; the project file holds none (`scripts/xcodeproj/check.py` fails if it does). To change a target, another build setting or the scheme, edit `App/project.yml` and run `scripts/generate-project.sh`, which regenerates the project with a pinned XcodeGen ([ADR-0010](docs/adr/0010-generate-the-xcode-project-with-pinned-xcodegen.md)). Commit both files. `scripts/check-all.sh` regenerates the project and fails if the committed one differs. Adding or removing a source file needs no regeneration: the app's folders are synchronized folders.

Toolchains: the package declares `swift-tools-version: 6.2`, so Xcode 26.3 (Swift 6.2) or later builds it and runs the watchOS 26 legs. The watchOS 27 SDK and simulators, which the `--os 27` commands and CI's watchOS 27 leg use, come with Xcode 27 (Swift 6.4), which needs macOS Tahoe 26.6 or later ([Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)).

Commits follow [Conventional Commits](https://www.conventionalcommits.org/); a hook checks the message.

## Card art

The free deck is the tarot Pamela Colman Smith illustrated for A. E. Waite, first published in 1909 and commonly known as the Rider–Waite–Smith deck. The design adds a Tarot de Marseille, sold as an optional in-app purchase.

Every deck uses public-domain art, and each records where its scans came from and why they may be used.

## Licence

| What | Licence |
| --- | --- |
| The code, and everything not listed below | MIT, in [`LICENSE`](LICENSE) |
| The original card text: `Decks/base-text.json` and `docs/content-style-guide.md` | CC BY 4.0, in [`LICENSE-TEXT`](LICENSE-TEXT) |
| Deck scans and art | Neither. Each deck's provenance record says where its scans came from and why they may be used ([ADR-0007](docs/adr/0007-launch-with-public-domain-decks-only.md)) |
| The skills vendored under `.claude/skills/` | Neither. They keep the terms of their upstream source, [well-worn-tools](https://github.com/Geoffe-Ga/well-worn-tools) |

The reasons are in [ADR-0018](docs/adr/0018-code-is-mit-and-card-text-is-cc-by-4.md).
