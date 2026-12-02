# feat(decks): build the Waite–Smith (1909) pack from public-domain 1909 scans

## Role

You are an image-pipeline engineer and provenance researcher who sources public-domain scans, documents their rights basis exactly, and prepares them with the repository's deck tool.

## Goal

`Decks/waite-smith-1909/` holds 78 re-mastered card images and thumbnails from an identified 1909-era printing, a complete provenance record, passes `validate`, meets the DATA-2 budgets, and is the app's default free deck.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #22, #24 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.3 (DATA-1, DATA-2, DATA-6); §10.5 IAP-12, IAP-13; REL-12; ADR-0005, ADR-0007
- **Files involved:**
  - `Decks/waite-smith-1909/deck.json`: manifest with `access: free` and provenance
  - `Decks/waite-smith-1909/cards/, thumbs/`: built by `scripts/deck build`
  - `docs/provenance/waite-smith-1909.md`: the evidence: printing, source URL, licence statement, date retrieved
- **Prior decisions:** ADR-0005: re-source from a 1909 printing; never the 1971 U.S. Games edition; never Wrist Arcana's processed files. Sources must state public domain or CC0. REL-12: never "Rider-Waite" or "Rider".
- **State of the world:** The tool (#21), library (#22), and base text (#23, #24) exist.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **Rights.** The owner confirms the chosen source and rights basis before the scans are committed. A lawyer's confirmation is a release task (#62), not a blocker here.

## Output Format

One pull request containing:

- [ ] The pack, committed (DATA-1)
- [ ] Each of the 78 images checked by eye at the smallest display size, recorded in the PR
- [ ] Budgets confirmed or revised in §8.3 with real numbers
- [ ] The development deck removed from `Decks/`
- [ ] No drive-by changes unrelated to the goal

## Examples

```json
"provenance": {
  "work": "Tarot illustrated by Pamela Colman Smith for A. E. Waite, first published in London in 1909.",
  "source": "<named printing>, scanned by <who>, <URL>",
  "rights": "<why this printing and these scans may be sold>"
}
```

## Constraints

**Scope fence:** No Marseille deck (Epic 6). No theme work beyond the manifest's colours.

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #25`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
