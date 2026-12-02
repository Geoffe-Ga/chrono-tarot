# feat(decks): add DeckLibrary and the bundle DeckSource, replacing the stub deck

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

The app loads deck packs from the bundle through `DeckSource` into one `DeckLibrary` built once in the composition root, the tracer draw uses a development pack instead of the stub deck, and images decode at display size off the main actor.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #21 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §9.2 `DeckLibrary`; §9.3; §10.3 `DeckSource`; DATA-3; ARCH-5; §2.3 (JSON re-read defect)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/DeckLibrary/`: `DeckSource` protocol, `BundleDeckSource`, `DeckLibrary`, image lookup
  - `Packages/ChronoTarotKit/Sources/AppShell/CompositionRoot.swift`: build the library once
  - `Decks/`: the fixture pack copied as a development deck until #25
- **Prior decisions:** Wrist Arcana re-parsed the same JSON whenever a view was rebuilt (§2.3). ADR-0006: decks are read through `DeckSource` so a downloaded source can be added later.
- **State of the world:** Validation and decoding exist (#19); the app still draws from `StubDeck` (#16).

## Output Format

One pull request containing:

- [ ] `DeckLibrary` with ≥ 95% coverage, tested over fixture packs
- [ ] `StubDeck` deleted; the UI smoke test still passes
- [ ] A test proving each manifest is decoded once per launch
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("The library loads each pack once")
func loadsOnce() async throws {
    let source = CountingDeckSource(wrapping: .fixtures)
    let library = try await DeckLibrary(source: source)
    _ = try await library.deck(id: "fixture")
    _ = try await library.deck(id: "fixture")
    #expect(await source.loads == 1)
}
```

## Constraints

**Scope fence:** No catalog, ownership, or active-deck persistence (Epic 6). No load-failure screen (that is #31).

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #22`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
