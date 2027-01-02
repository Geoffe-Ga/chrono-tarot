# Architecture and product decisions

Each file records one decision: what was decided, why, what else was considered, and what follows from it. The [specification](../SPEC.md) cites these by number.

| ADR | Decision | Status |
| --- | --- | --- |
| [0001](0001-support-watchos-26-and-27.md) | Support watchOS 26 and 27 | Accepted |
| [0002](0002-card-of-the-day-with-moon-phase.md) | Version 1 adds a card of the day, with a moon-phase stamp on that card only | Accepted |
| [0003](0003-independent-draws-upright-by-default.md) | Draws are independent, and upright unless reversals are turned on | Accepted |
| [0004](0004-card-text-drafted-then-owner-edited.md) | Card text is drafted for the project and approved by the owner | Accepted; amended by ADR-0038 |
| [0005](0005-remaster-the-base-deck-art.md) | The base deck's art is re-sourced from a 1909 printing and re-mastered | Accepted |
| [0006](0006-bundle-decks-and-unlock-on-purchase.md) | Decks ship inside the app and are unlocked by purchase | Accepted |
| [0007](0007-launch-with-public-domain-decks-only.md) | Launch with public-domain decks only | Accepted; amended by ADR-0042 |
| [0008](0008-add-claude-review-workflows.md) | Add the Claude review workflows | Accepted; amended by ADR-0009 |
| [0009](0009-adapt-the-claude-workflows-to-the-workflow-audit.md) | Adapt the Claude workflows to the workflow audit | Accepted; the owner may reverse it |
| [0010](0010-generate-the-xcode-project-with-pinned-xcodegen.md) | Generate the Xcode project with a pinned XcodeGen | Accepted; the owner may reverse it |
| [0011](0011-download-the-watchos-26-runtime-in-ci.md) | Download the watchOS 26 simulator runtime in CI | Superseded by ADR-0013 |
| [0012](0012-features-save-through-journal-and-tests-share-a-support-target.md) | Features reach the journal through Journal's protocol, and tests share a TestSupport target | Accepted; the owner may reverse it |
| [0013](0013-test-watchos-26-on-the-macos-26-image.md) | Build the watchOS 26 leg on `xcode-27` and test it on `macos-26` | Accepted, amended by ADR-0017 and ADR-0023; the owner may reverse it |
| [0014](0014-check-the-deck-accent-against-its-gradient-in-tarotcore.md) | Check a deck's accent against its gradient, at 3:1, in TarotCore | Accepted; extended by ADR-0040 |
| [0015](0015-encode-deck-images-with-pinned-pillow-heif.md) | Encode deck images with pinned Pillow and pillow-heif | Accepted; the owner may reverse it |
| [0016](0016-bundle-a-development-pack-in-debug-builds-only.md) | Bundle a development pack in Debug builds only | Accepted; extended to a second pack by ADR-0030 |
| [0017](0017-build-the-watchos-26-unit-tests-with-xcode-26.md) | Build the watchOS 26 unit tests with Xcode 26 on `macos-26` | Accepted; amended by ADR-0023; the owner may reverse it |
| [0018](0018-code-is-mit-and-card-text-is-cc-by-4.md) | The code is MIT, and the original card text is CC BY 4.0 | Accepted |
| [0019](0019-each-package-module-has-its-own-string-catalog.md) | Each package module has its own String Catalog | Accepted |
| [0020](0020-settings-live-in-their-own-module.md) | Settings live in their own module, in the standard defaults for now | Accepted; amended by ADR-0022, ADR-0024 and ADR-0043 |
| [0021](0021-reference-reads-decks-through-deck-browsing.md) | Reference reads decks through DeckLibrary's read-only DeckBrowsing protocol | Accepted; extended by ADR-0035 |
| [0022](0022-list-settings-sit-beside-the-bool-settings.md) | List settings sit beside the Bool settings, and Reference reads only them | Accepted; extended by ADR-0030; the owner may revise it |
| [0023](0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md) | Split the watchOS 27 leg into build, test and strict-build jobs | Accepted; amended by ADR-0041; the owner may reverse it |
| [0024](0024-the-journal-and-settings-live-in-the-app-group.md) | The journal is a versioned SwiftData store in the App Group, and the settings move there with a one-time copy | Accepted; the owner may revise it; amended by ADR-0033 |
| [0025](0025-journal-reads-decks-through-deck-lookup.md) | The Journal reads decks through DeckLibrary's read-only DeckLookup protocol | Accepted; the owner may revise it |
| [0026](0026-draw-edits-notes-through-the-journal-editor-appshell-hands-in.md) | Draw edits notes through the Journal's editor, which AppShell hands in, and the store owns the note rules | Accepted; the owner may revise it |
| [0027](0027-protect-the-journal-until-first-unlock-and-run-without-a-store-that-will-not-open.md) | The journal is protected until first unlock, and the app runs on without a store that will not open, leaving it untouched | Accepted; the owner may revise it |
| [0028](0028-the-widget-extension-is-a-thin-target-over-a-widgets-module.md) | The widget extension is a thin target over a Widgets module, and the intents live in AppShell | Accepted; the owner may revise it; amended by ADR-0033 |
| [0029](0029-the-draw-intent-runs-in-the-app-process-on-the-root-the-app-registers.md) | The draw intent runs in the app's process, on the composition root the app registers as it starts | Accepted; the owner may revise it |
| [0030](0030-the-deck-library-decides-the-active-deck-from-a-stored-choice-and-an-entitlement-provider.md) | The deck library decides the active deck, from a stored choice and an entitlement provider | Accepted; the owner may revise it; extended by ADR-0035 |
| [0031](0031-a-card-entity-is-a-position-and-a-name-and-the-app-target-holds-the-app-shortcuts.md) | A card entity is a position and a name, and the app target holds the App Shortcuts | Accepted; the owner may revise it |
| [0032](0032-the-journal-is-the-only-record-of-the-card-of-the-day.md) | The journal is the only record of the card of the day, and a card's day ends where it was drawn and where the wearer is | Accepted; the owner may revise it |
| [0033](0033-the-widget-reads-the-journal-read-only-and-the-app-reloads-it.md) | The widget reads the journal read-only, the app reloads it, and a tap only shows | Accepted; the owner may revise it |
| [0034](0034-the-draw-control-opens-the-app-and-asks-draw-to-draw.md) | The draw control opens the app and asks Draw for its ordinary draw | Accepted; the owner may revise it |
| [0035](0035-the-deck-library-hands-out-a-locked-decks-preview-cards-alone.md) | The deck library hands out a locked deck's preview cards alone, and Decks sells through DeckSelling | Accepted; the owner may revise it |
| [0036](0036-storekit-tests-run-in-a-host-app-of-their-own.md) | The StoreKit tests run in a host app of their own | Accepted; the owner has not ruled on it and may reverse it |
| [0037](0037-the-app-store-decides-what-is-owned-and-an-unfinished-check-is-not-an-answer.md) | The App Store decides what is owned, and an unfinished check is not an answer | Accepted; the owner has not ruled on it and may reverse it |
| [0038](0038-later-card-text-ships-without-the-owners-review.md) | Later card text ships without the owner's review | Accepted |
| [0039](0039-storekits-record-on-the-watch-is-the-ownership-cache.md) | StoreKit's record on the watch is the ownership cache | Accepted, on a check on a real watch before the first release |
| [0040](0040-the-interface-colours-are-derived-from-the-decks-theme.md) | The interface's colours are derived from the deck's theme, and carried in the environment | Accepted; extends ADR-0014; the owner has not ruled on it and may reverse it |
| [0041](0041-split-the-strict-build-by-platform-and-analyze-by-rule.md) | Split the strict build by platform, and `swiftlint analyze` by rule | Accepted; amends ADR-0023; the owner has not ruled on it and may reverse it |
| [0042](0042-the-free-deck-is-named-roses-and-lilies-tarot.md) | The free deck is named "Roses & Lilies Tarot (1909)" | Accepted; amends ADR-0007 |
| [0043](0043-draws-controls-lie-level-with-the-clock.md) | Draw's controls lie level with the clock, as an overlay and not a toolbar | Accepted; amends ADR-0020 |

ADRs 0001 to 0008 were decided by the owner on 2026-12-02, on a decision sheet that laid out the options, trade-offs, costs, and risks for each. Its source is [`../decisions/2026-12-02-chronotarot-scope.json`](../decisions/2026-12-02-chronotarot-scope.json); `.claude/skills/decide/scripts/build.py` turns it back into the page.

## Adding one

1. Copy the shape of an existing ADR: status, context, decision, options considered, consequences.
2. Number it next in sequence and name the file after the decision, not the question.
3. Add a row to the table above, and cite the ADR from the spec wherever it changes a requirement.

An accepted ADR is not edited to say something different. A new ADR supersedes it, and the old one's status says which.
