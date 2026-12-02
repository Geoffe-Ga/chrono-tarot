# build(app): create the project, the ChronoTarotKit package, and the empty iOS container

## Role

You are a senior iOS/watchOS build and CI engineer who knows Xcode 27 build settings, `xcodebuild`, simulator runtimes, and GitHub Actions hardened to pass zizmor in pedantic mode.

## Goal

A clean clone opens `App/ChronoTarot.xcodeproj`, builds the watch app scheme, and launches on a watchOS 26 and a watchOS 27 simulator to a paged `TabView` of three placeholder areas (Reference, Draw, Journal) that opens on Draw.

## Context

- **Parent epic:** #5
- **Predecessor issue(s):** none: this is the first issue of the decomposition
- **SPEC section:** `docs/SPEC.md` §5, §6.1, §9.1, §9.2, §13.5 (REL-9, REL-11)
- **Files involved:**
  - `App/ChronoTarot.xcodeproj`: watch app target, iOS container target (`watchapp2-container`, no sources), UI test target
  - `App/ChronoTarot Watch App/`: `@main` entry point only; it calls into `AppShell`
  - `Packages/ChronoTarotKit/Package.swift`: every module in §9.2 as a target with the import rules of that table
  - `Packages/ChronoTarotKit/Sources/<Module>/`: one placeholder type per module so each compiles
  - `Packages/ChronoTarotKit/Tests/<Module>Tests/`: one Swift Testing suite per module
- **Prior decisions:** ADR-0001 (deployment target watchOS 26.0, built with the watchOS 27 SDK). CLAUDE.md non-negotiable 1: the iOS target is an empty container, never removed and never given code.
- **State of the world:** Nothing exists yet. The repository holds lint config, the spec, and ADRs only.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Bundle identifiers.** §5 assumes `com.creekmasons.ChronoTarot` and `com.creekmasons.ChronoTarot.watchkitapp` from Wrist Arcana's pattern. The owner must confirm them in a comment on this issue before the project is created; do not pick them yourself.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Confirm the Swift version Xcode 27 bundles (§5) and record it in the README.

## Output Format

One pull request containing:

- [ ] The Xcode project with the three targets and a watch app scheme that never builds the container (REL-11)
- [ ] `ChronoTarotKit` with all §9.2 modules and their allowed imports
- [ ] `AppShell.RootView` with a three-page `TabView`, Draw selected at launch
- [ ] A Swift Testing test proving the root model starts on Draw
- [ ] README section on opening and building the project
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("The app opens on the Draw area")
@MainActor
func opensOnDraw() {
    let model = RootModel()
    #expect(model.selectedArea == .draw)
}
```

## Constraints

**Scope fence:** No draw logic, no deck data, no persistence, and no CI changes: those are #14 to #17. Nothing may depend on when the `TabView` selection changes mid-swipe (§6.1).

**No suppressions (this repository's rule, stricter than the skill default):**

> No `swiftlint:disable`, `swiftformat:disable`, `# noqa`, `# type: ignore`, `# pylint: disable`, `# shellcheck disable=`, `# zizmor: ignore`, or any other silencer, and no `@unchecked Sendable`, `nonisolated(unsafe)`, `try?`, or `fatalError`. There is no escape hatch: `no_suppression_comments` and the `no-suppressions` hook enforce it. If a rule is wrong for the project, change the config in its own pull request with the reason written down (`docs/linting.md`).

**Non-negotiables (CLAUDE.md):** wrist only, with no code in the iOS container; no network requests; every draw uses the injected `RandomNumberGenerator`; rewrite, don't port, Wrist Arcana; no skipped, retried, or quarantined tests; public-domain art only, with provenance.

**Tracer-code invariant:** the app still launches and draws after this PR merges (§12.6). If your change breaks another area, you have gone outside scope: revert and re-plan.

## Definition of Done (stay-green, §12.6)

- [ ] A failing test came first (Swift Testing for unit tests; XCTest only for XCUITest), and it is deterministic: seeded randomness, an instant clock, a fixed date and calendar, an in-memory store (QE-7)
- [ ] `scripts/check-all.sh` exits 0, with watch tests passing on watchOS 26 **and** 27 once #14 has landed
- [ ] Coverage thresholds hold: `TarotCore` 100%, services and feature models at least 95% (§12.3), none lowered
- [ ] No suppressions added; public declarations documented
- [ ] `docs/SPEC.md` updated if behaviour changed; a new ADR if an architectural choice was made
- [ ] The app still launches and draws
- [ ] Conventional Commit messages; the PR body has `Refs #5` and `Closes #13`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
