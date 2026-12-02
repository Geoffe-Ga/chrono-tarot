# feat(core): layer base text under deck overrides and validate packs with typed errors

## Role

You are a senior Swift engineer writing pure, Foundation-only domain code in the `TarotCore` module of `Packages/ChronoTarotKit`, test-first with Swift Testing.

## Goal

`TarotCore` resolves every card of a pack by layering the base text under the manifest's overrides, and rejects any pack that breaks a §8.5 rule with a typed `DeckValidationError` naming the rule and the card.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #18 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.2 Card content; §8.5 Validation; DATA-6; A11Y-3 (theme contrast)
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/BaseText.swift`: the base-text format: title, upright, reversed, keywords per orientation, summary
  - `Packages/ChronoTarotKit/Sources/TarotCore/ResolvedDeck.swift`: layering, numeral and order defaults, overrides
  - `Packages/ChronoTarotKit/Sources/TarotCore/DeckValidator.swift`: every rule in §8.5
  - `Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures/decks/invalid-*/`: one failing fixture per rule
- **Prior decisions:** ADR-0007: the Marseille deck overrides titles, numerals, and order (`major.08` → "La Force", XI, 11th), so layering must handle all three.
- **State of the world:** Positions and the decoder exist from #18.

## Output Format

One pull request containing:

- [ ] Layering and validation, one test per §8.5 rule using a failing fixture
- [ ] A contrast check for theme colours against the text tokens
- [ ] Doc comments on the public API
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("A deck override wins over the base text and its numeral")
func override() throws {
    let deck = try ResolvedDeck(manifest: .marseilleFixture, base: .fixture)
    let strength = try #require(deck.card(.major(8)))
    #expect(strength.title == "La Force")
    #expect(strength.numeral == "XI")
    #expect(strength.order == 11)
}
```

## Constraints

**Scope fence:** No real card text (that is #23 and #24) and no Python (that is #20).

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #19`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
