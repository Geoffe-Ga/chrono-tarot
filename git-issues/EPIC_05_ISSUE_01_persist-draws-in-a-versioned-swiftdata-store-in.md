# feat(journal): persist draws in a versioned SwiftData store in the App Group

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

Draws are saved by an actor `JournalStore` over SwiftData schema version 1 with a migration plan, in the App Group container, the app uses it instead of the in-memory store, and the Journal area lists persisted entries newest first after relaunch.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #17 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.6 The journal; DATA-4; §5 Persistence; §9.2 `Journal`; ARCH-2, ARCH-7
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/Journal/`: `JournalSchemaV1`, `JournalMigrationPlan`, `SwiftDataJournalStore`
  - `App/ChronoTarot Watch App/*.entitlements`: App Group
  - `Packages/ChronoTarotKit/Sources/AppShell/CompositionRoot.swift`: live store on disk; in-memory under the UI-test launch argument (QE-8)
- **Prior decisions:** Every §8.6 field from the first release, including the snapshot fields and `kind` (FR-JRN-10, ADR-0002). Features never see SwiftData types (ARCH-2).
- **State of the world:** `JournalStore` is a protocol with an in-memory implementation from #16.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **App Group identifier.** It derives from the bundle identifiers the owner confirms on #13.

## Output Format

One pull request containing:

- [ ] Store tests over an in-memory SwiftData container
- [ ] A migration-plan test harness ready for v2
- [ ] ≥ 95% coverage
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("An entry round-trips with its snapshot")
func roundTrip() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    try await store.save(.fixture(cardTitle: "The Star"))
    #expect(try await store.entries(page: .first).map(\.cardTitle) == ["The Star"])
}
```

## Constraints

**Scope fence:** Plain list only; grouping and paging are #38. Store-open failure is #42.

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #37`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
