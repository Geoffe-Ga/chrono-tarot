# feat(journal): add, edit, and delete notes with sanitizing and privacy

## Role

You are a senior watchOS engineer fluent in Swift 6 (complete concurrency checking), SwiftUI, Swift Testing, and test-driven development, working in the ChronoTarot repository.

## Goal

A note can be added, edited, or deleted from entry detail and from Draw's card detail, holding at most 500 characters after trimming, removing control characters, and collapsing blank-line runs, and note text is logged private and hidden in Always On and the app switcher.

## Context

- **Parent epic:** #9
- **Predecessor issue(s):** #39, #27 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §7.3 FR-JRN-4; NFR-8; UX-6; ARCH-10
- **Files involved:**
  - `Packages/ChronoTarotKit/Sources/TarotCore/NoteSanitizer.swift`: pure sanitizing
  - `Packages/ChronoTarotKit/Sources/JournalFeature/`: note editor
  - `Packages/ChronoTarotKit/Sources/DrawFeature/`: replace the placeholder note action from #27
- **Prior decisions:** One navigation model per feature (ARCH-11); Wrist Arcana's sheet binding ignored dismissal (§2.3).
- **State of the world:** Detail exists (#39); Draw's note action is a placeholder.

## Output Format

One pull request containing:

- [ ] `NoteSanitizer` with 100% coverage, table-driven
- [ ] Editor model tests including dismissal
- [ ] `privacySensitive()` on note text
- [ ] No drive-by changes unrelated to the goal

## Examples

```swift
@Test("Sanitizing trims, strips controls, and collapses blank lines")
func sanitize() {
    #expect(NoteSanitizer.clean("  hi\u{0007}\n\n\n\nthere  ") == "hi\n\nthere")
}
```

## Constraints

**Scope fence:** No deleting entries (#41).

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
- [ ] Conventional Commit messages; the PR body has `Refs #9` and `Closes #40`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
