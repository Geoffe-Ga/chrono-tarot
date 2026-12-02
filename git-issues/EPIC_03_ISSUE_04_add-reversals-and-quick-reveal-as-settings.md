# feat(draw): add reversals and quick reveal as settings

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

A Settings screen reached from the Draw toolbar offers reversals and quick reveal, both off by default and persisted in the App Group defaults, and with reversals on each draw is upright or reversed by an independent fair choice.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #27 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.1 FR-DRAW-3; §7.4 FR-SET-1 (in part); §11 RNG-3; DATA-5; UX-1; ADR-0003
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/DrawEngine.swift`: orientation via `Bool.random(using:)` only when enabled
  - `Packages/ChronoTarotKit/Sources/AppShell/Live/Settings.swift`: typed wrapper over App Group defaults
  - `Packages/ChronoTarotKit/Sources/DecksFeature/SettingsView.swift`: the two toggles
- **Prior decisions:** ADR-0003: upright by default; reversed meanings still shown in Reference regardless.
- **State of the world:** Draws are upright only (#26); quick reveal is not yet configurable.

## Output Format

One pull request containing:

- [ ] Engine tests: with reversals off no randomness is drawn for orientation; on, a counting generator yields equal upright and reversed counts
- [ ] Settings wrapper tests against an in-memory defaults suite
- [ ] Quick reveal skips the ceremony entirely (UX-1)
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("With reversals off, every draw is upright")
func uprightByDefault() {
    var generator = CountingGenerator()
    let draws = (0..<156).map { _ in
        DrawEngine.draw(from: CardPosition.allCases, reversals: false, using: &generator)
    }
    #expect(draws.allSatisfy { $0.orientation == .upright })
}
```

## Constraints

**Scope fence:** Restore Purchases and About belong to #47 and #60; leave their rows out.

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #29`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
