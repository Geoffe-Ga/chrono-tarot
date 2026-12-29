# Claude Code project context: ChronoTarot

ChronoTarot is a watch-only tarot app for watchOS 26 and later, built with the watchOS 27 SDK: a fast card reference for people reading with a physical deck, and a cryptographically secure draw for people without one. It is a from-scratch rewrite of Wrist Arcana.

The product source of truth is [`docs/SPEC.md`](docs/SPEC.md). Read it before designing anything.

Decisions and the reasons for them are in [`docs/adr/`](docs/adr/README.md). A new architectural choice gets a new ADR; a settled one is not reopened without the owner. Section 15 of the spec lists two defaults and the assumptions still to confirm; when work depends on one of those, flag it instead of picking an answer.

**Status:** the walking skeleton (epic 1) is in place. `App/project.yml` generates the Xcode project with a pinned XcodeGen; the watch app threads a tracer draw from the deck library (in Debug builds, the generated development pack, ADR-0016) into an in-memory journal; the iOS container is empty, as it must stay; and the app's logic lives in the twelve modules of the `ChronoTarotKit` package. CI runs the gate, TarotCore's tests on Linux, the archive guard, and builds and tests on watchOS 26 and 27. The ADR index, [`docs/adr/README.md`](docs/adr/README.md), lists every decision made so far.

## Non-negotiables

1. **Wrist only.** No iOS app, no companion, no WatchConnectivity. The iOS target that will exist is an empty container the App Store requires for distribution; never add code or UI to it, and never remove it.
2. **Offline.** The app makes no network requests of its own. StoreKit is the only path to Apple. The `no_networking` lint rule enforces this.
3. **Secure draws.** Every draw uses the injected `RandomNumberGenerator`, which is `SystemRandomNumberGenerator` in the app and a seeded generator in tests. The `no_insecure_random` lint rule enforces this.
4. **Rewrite, don't port.** Wrist Arcana is the reference for features and flow. Do not copy its code; spec section 2 lists the defects to avoid.
5. **No shortcuts.** No lint suppressions, no skipped or commented-out tests, no lowered thresholds. Fix the cause.
6. **A flaky test is worse than no test.** Fix its root cause, decouple what it tests, or delete it with a stated reason. Never retry, quarantine, or skip it to get green. CI has no retries.
7. **Public-domain art only.** A deck ships only with a provenance record that says where its scans came from and why they may be sold (ADR-0007).

## Commands

Run everything from the repository root, with relative paths.

```bash
scripts/bootstrap.sh          # once per clone
scripts/check-all.sh          # the gate: every check, exactly as CI runs it
scripts/strict-build.sh --changed  # before the gate: unused imports in the Swift files this branch changed
scripts/lint-swift.sh --fix   # format Swift and apply safe lint fixes
scripts/lint/selftest.py      # prove the Swift lint rules still work
```

`scripts/check-all.sh` must exit 0 before every push. Use the scripts, not the tools directly: the scripts pin versions and supply SourceKit on Linux.

On Linux (including Claude Code cloud sessions) SwiftLint runs inside a pinned Swift container, so Docker must be running: start it with `dockerd` if `docker info` fails.

## Standards

- **Lint:** [`docs/linting.md`](docs/linting.md) explains every rule. SwiftFormat owns layout, SwiftLint owns meaning, and both are pinned.
- **Tests first.** Write the failing test, then the code. Unit tests use Swift Testing; XCTest is for XCUITest targets only.
- **Deterministic tests.** Inject the clock, the date, and the random generator. No sleeps, no wall clock, no real randomness in assertions.
- **Commits:** Conventional Commits (`feat(draw): …`), one logical change each. A hook checks the message.
- **Swift:** Swift 6 language mode, `@Observable` rather than `ObservableObject`, structured concurrency only, design tokens rather than literal colours or fonts.

## Layout

```text
chrono-tarot/
├── App/
│   ├── project.yml               # XcodeGen spec: the source of truth for the project (ADR-0010)
│   ├── ChronoTarot.xcodeproj/    # generated from project.yml; never edit by hand
│   ├── Config/                   # Project, Compiler (strict settings) and Identity xcconfigs
│   ├── ChronoTarot Watch App/    # the watch app's entry point and assets; logic lives in the package
│   ├── ChronoTarotUITests/       # XCUITest smoke tests on the watch simulator
│   ├── StoreKitTests/            # tests of StoreKit and of purchases over it, in StoreTestHost (ADR-0036)
│   ├── StoreTestHost/            # an empty watch app for those tests; never shipped, never add code to it
│   └── Products.storekit         # the products StoreKit's test store sells: one for each premium pack
│                                 # Note: the ChronoTarot iOS container target has no folder here, because it
│                                 # has no sources. Keep it empty.
├── Packages/ChronoTarotKit/      # the Swift package: one module per area, each with its tests
│   ├── Sources/                  # TarotCore, DeckLibrary, DeckStore, DrawService, Journal, DesignSystem,
│   │                             # DrawFeature, ReferenceFeature, JournalFeature, DecksFeature,
│   │                             # AppShell, TestSupport
│   └── Tests/
├── docs/SPEC.md                  # the specification
├── docs/adr/                     # decisions and their reasons
├── docs/design/                  # the app icon's SVG source
├── docs/decisions/               # the owner's decision sheets behind the ADRs
├── docs/linting.md               # lint standards and their reasons
├── docs/performance.md           # how launch, draw and frame rate are measured on a watch, and the results
├── docs/release-checklist.md     # what a person checks before each release
├── git-issues/                   # the epic and issue bodies the backlog was filed from
├── scripts/                      # check-all, bootstrap, lint runner, project generator, strict build,
│   │                             # package and watch tests, archive guard, pinned-tool installer
│   ├── ci/                       # Python behind the strict build, coverage gate and archive guard, with tests
│   ├── lint/                     # fixtures and self-test for the Swift lint rules
│   ├── tools/                    # pinned tool versions and their installers
│   └── xcodeproj/                # the Xcode project check and its self-test
├── .claude/skills/               # skills imported from well-worn-tools (vendored; do not edit here)
├── .github/                      # CI, Claude review, the Discord merge recap and Dependabot
└── .swiftformat, .swiftlint.yml, .pre-commit-config.yaml, pyproject.toml
```

## Skills

`.claude/skills/` is a copy of the distributable skills in [well-worn-tools](https://github.com/Geoffe-Ga/well-worn-tools). Change a skill there and re-import it; a local edit would be overwritten by the next import.

Several skills carry Python or TypeScript examples. Where a skill's example conflicts with this file or `docs/linting.md`, this repository's rules win.

The ones this project leans on:

| Stage | Skills |
| --- | --- |
| Decide | `decide`, `architectural-decisions` |
| Plan | `spec-decomposition`, `tracer-code` |
| Build | `stay-green`, `testing`, `mutation-testing`, `max-quality-no-shortcuts`, `bug-squashing-methodology` |
| Ship | `git-workflow`, `review-diff`, `preflight`, `ci-debugging`, `address-feedback` |
