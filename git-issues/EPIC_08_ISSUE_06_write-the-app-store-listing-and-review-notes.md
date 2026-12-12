# docs(release): write the App Store listing and review notes that argue guideline 4.3(b)

## Role

You are a release engineer and App Store specialist preparing a watch-only app for App Review under guideline 4.3(b).

## Goal

The listing (name, category, age rating, copy, screenshots at each required size) and review notes are written for a reference and reflection tool, lead with Reference and the complication, explain how to reach and buy a locked deck and where Restore is, and never use "fortune", "prediction", "Rider", or "Rider-Waite".

## Context

- **Parent epic:** #12
- **Predecessor issue(s):** #60 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §13.1, §13.2 (REL-1 to REL-3, REL-12), §13.3 (REL-4, REL-5), §13.4 (REL-7, REL-8)
- **Files involved:**
  - `docs/app-store/listing.md`: copy and metadata
  - `docs/app-store/review-notes.md`: the four-point case
  - `docs/app-store/screenshots/`: captured from the simulator
- **Prior decisions:** §13.1's four points. REL-12's trademark rule.
- **State of the world:** The app is feature-complete.

### Needs the owner

Raise these with the owner; do not choose an answer (CLAUDE.md, spec §15).

- **New App Store record.** Confirm REL-3: a new record, not Wrist Arcana's.
- **Paid-apps agreement.** Tax and banking must be complete before submission (REL-7).
- **Rights.** A lawyer's confirmation of the rights positions in ADR-0007.
- ~~**Licence.** The repository is public and has no licence file (§15).~~ Resolved 2026-12-04 by [ADR-0018](../docs/adr/0018-code-is-mit-and-card-text-is-cc-by-4.md): MIT for the code and CC BY 4.0 for the original card text, in `LICENSE` and `LICENSE-TEXT`. Nothing to raise (noted 2026-12-11, #111).

## Output Format

One pull request containing:

- [ ] Listing and notes for owner review
- [ ] A check that fails if the listing uses a forbidden word
- [ ] No drive-by changes unrelated to the goal

## Examples

The review notes open: "ChronoTarot is a card reference for people who read with a physical deck …"

## Constraints

**Scope fence:** No App Store Connect actions; those are #63 and the owner's.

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
- [ ] Conventional Commit messages; the PR body has `Refs #12` and `Closes #62`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
