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

## Status

Pre-development. This repository currently holds the engineering foundation and the product specification; the app itself has not been written yet.

| What | Where |
| --- | --- |
| Product and technical specification | [`docs/SPEC.md`](docs/SPEC.md) |
| Decisions and the reasons for them | [`docs/adr/`](docs/adr/README.md) |
| Lint standards and the reasons behind them | [`docs/linting.md`](docs/linting.md) |
| Guidance for AI agents working here | [`CLAUDE.md`](CLAUDE.md) |
| Development skills (imported from well-worn-tools) | [`.claude/skills/`](.claude/skills/) |

ChronoTarot is a from-scratch rewrite of [Wrist Arcana](https://github.com/Geoffe-Ga/wrist-arcana). It keeps that app's offline-first design, its features, and its flow, and replaces all of its code.

## Platform

- watchOS 26 and later, built with Xcode 27 and Swift 6
- SwiftUI with Liquid Glass
- Apple Watch only

The App Store requires a watch-only app to ship inside a small iOS "container" target. That container holds no code and no interface. It is packaging, not a companion app.

## Developing

```bash
scripts/bootstrap.sh    # once per clone: virtualenv, git hooks, pinned lint tools
scripts/check-all.sh    # every check, exactly as CI runs it
```

Requirements today: Python 3.12 or newer, and either macOS or Linux with Docker (SwiftLint needs a Swift toolchain, and on Linux the scripts get it from a pinned container image). Building the app will need a Mac with Xcode 27.

Commits follow [Conventional Commits](https://www.conventionalcommits.org/); a hook checks the message.

## Card art

The free deck is the tarot Pamela Colman Smith illustrated for A. E. Waite, first published in 1909 and commonly known as the Rider–Waite–Smith deck. A Tarot de Marseille is planned as an in-app purchase.

Every deck uses public-domain art, and each records where its scans came from and why they may be used.
