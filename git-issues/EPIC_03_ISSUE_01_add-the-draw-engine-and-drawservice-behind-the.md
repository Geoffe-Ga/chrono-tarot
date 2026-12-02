# feat(draw): add the draw engine and DrawService behind the existing draw control

## Role

You are a senior Swift engineer writing pure, Foundation-only domain code in the `TarotCore` module of `Packages/ChronoTarotKit`, test-first with Swift Testing.

## Goal

Every draw, from the UI or later from intents, goes through one `DrawService` that chooses a card with a stateless, unbiased engine taking the generator as a parameter and then saves it, and a counting-generator test proves each of the 78 cards is chosen equally often.

## Context

- **Parent epic:** #7
- **Predecessor issue(s):** #22 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §11 Randomness (RNG-1 to RNG-7); §7.1 FR-DRAW-1, FR-DRAW-2, FR-DRAW-7; §9.2 `DrawService`; NFR-2; ADR-0003
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/DrawEngine.swift`: uniform choice via `Int.random(in:using:)`; no state
  - `Packages/ChronoTarotKit/Sources/DrawService/`: draw then save; protocol plus live implementation
  - `Packages/ChronoTarotKit/Sources/DrawFeature/DrawModel.swift`: calls `DrawService`; ignores a second activation in flight
- **Prior decisions:** ADR-0003: independent draws, no no-repeat memory. RNG-6: nothing seeds, stores, or logs generator state; time is never an input. Wrist Arcana built a view model for Siri (§2.3); `DrawService` is the shared path.
- **State of the world:** The tracer draw from #16 picks from the library (#22) with a stub choice inside `DrawModel`.

## Output Format

One pull request containing:

- [ ] Engine with 100% coverage; `DrawService` and `DrawModel` with ≥ 95%
- [ ] The counting-generator fairness test and an exact-outcome seeded test
- [ ] A test that a second activation during a draw is ignored (FR-DRAW-7)
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Every card is chosen equally often across a full counting cycle")
func unbiased() {
    var counts: [CardPosition: Int] = [:]
    var generator = CountingGenerator()
    for _ in 0..<(78 * 64) {
        counts[DrawEngine.choose(from: CardPosition.allCases, using: &generator), default: 0] += 1
    }
    #expect(Set(counts.values) == [64])
}
```

## Constraints

**Scope fence:** Upright only; reversals are #29. No reveal animation (#27). No statistical tests on real randomness (§11).

No modulo arithmetic on random values (RNG-2). The lint rule `no_insecure_random` must stay green without exceptions.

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
- [ ] Conventional Commit messages; the PR body has `Refs #7` and `Closes #26`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
