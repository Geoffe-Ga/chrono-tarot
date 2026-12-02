# feat(decks): build the Tarot de Marseille pack from public-domain Conver scans

## Role

You are an image-pipeline engineer and provenance researcher who sources public-domain scans, documents their rights basis exactly, and prepares them with the repository's deck tool.

## Goal

`Decks/tarot-de-marseille/` holds 78 images and thumbnails from public-domain scans of a Conver-model print, a manifest with French titles, suit names, its own numerals and order, premium access with a product ID, and a complete provenance record, passing `validate`.

## Context

- **Parent epic:** #10
- **Predecessor issue(s):** #46, #21 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.1 (Marseille example); §8.3; §10.5 IAP-12, IAP-13; ADR-0007
- **Files involved:**
  - `Decks/tarot-de-marseille/deck.json`: overrides: Le Mat unnumbered, untitled Death, Justice VIII, La Force XI
  - `docs/provenance/tarot-de-marseille.md`: evidence, including the source's commercial terms
  - `App/ChronoTarot Watch App/Products.storekit`: the product
- **Prior decisions:** ADR-0007: scans of historical prints only; never modern restorations (1930 Grimaud, 1997 Camoin–Jodorowsky).
- **State of the world:** Premium flows exist (#46).

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Rights.** The owner confirms the scan source and its commercial-reuse terms before files are committed (ADR-0007).

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- The terms on which Gallica's scans may be reused commercially (Appendix B).

## Output Format

One pull request containing:

- [ ] The pack within DATA-2 budgets
- [ ] Provenance record and evidence file
- [ ] Tests that `major.08` resolves to La Force, XI, eleventh
- [ ] No drive-by changes unrelated to the goal

## Examples

Reference on the Marseille deck lists the Major Arcana with Justice at VIII before La Force at XI.

## Constraints

**Scope fence:** Pip and court text is #49; this issue carries titles and structure only.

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
- [ ] Conventional Commit messages; the PR body has `Refs #10` and `Closes #48`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
