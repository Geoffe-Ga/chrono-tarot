# feat(core): define card positions, the deck.json schema, and its Swift decoder

## Role

You are a senior Swift engineer writing pure, Foundation-only domain code in the `TarotCore` module of `Packages/ChronoTarotKit`, test-first with Swift Testing.

## Goal

`TarotCore` decodes a `deck.json` that conforms to `schemas/deck.schema.json` into a typed `DeckManifest`, and one fixture pack with all 78 positions and tiny placeholder images decodes in a Swift test that runs on Linux.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #17 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.1 Card identity; §8.3 Deck packs; TOOL-3; ARCH-3
- **Files involved:**
  - `schemas/deck.schema.json`: the contract (TOOL-3)
  - `Packages/ChronoTarotKit/Sources/TarotCore/CardPosition.swift`: the 78 stable identifiers; `major.08` is always Strength
  - `Packages/ChronoTarotKit/Sources/TarotCore/DeckManifest.swift`: `Codable` manifest, `access`, `theme`, `groups`, `provenance`, per-card overrides
  - `Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures/decks/`: one valid fixture pack, shared later with the Python tool
- **Prior decisions:** Positions name slots, not printed numbers (§8.1). `TarotCore` imports Foundation only (ARCH-3).
- **State of the world:** `TarotCore` has the stub deck from #16.

## Output Format

One pull request containing:

- [ ] The schema, `CardPosition`, and `DeckManifest`
- [ ] Decoder tests over the fixture, including `schemaVersion` and an unknown `access.kind` rejected with a typed error
- [ ] 100% line coverage on the new code
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Position identifiers round-trip and number 78")
func positions() throws {
    #expect(CardPosition.allCases.count == 78)
    #expect(CardPosition(rawValue: "wands.11")?.rank == .page)
}
```

## Constraints

**Scope fence:** No layering of base text and no §8.5 rules: those are #19. No Python yet: #20.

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #18`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
