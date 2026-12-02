# feat(deck-tool): add `build` to make HEIC cards and thumbnails within the size budget

## Role

You are a senior Python engineer writing a small, fully typed command-line tool (mypy strict, ruff) under `scripts/`, test-first with pytest.

## Goal

`scripts/deck build <scans> <pack>` turns source scans into HEIC card images and thumbnails at one resolution sized for the largest supported display, and reports per-image and per-deck sizes, failing when a deck exceeds the DATA-2 budgets.

## Context

- **Parent epic:** #6
- **Predecessor issue(s):** #20 (must be merged first)
- **SPEC section:** `docs/SPEC.md` §8.3 DATA-1, DATA-2; §8.4 TOOL-2
- **Files involved:**
  - `scripts/deck/build.py`: crop, resize, encode, report
  - `scripts/deck/tests/`: tests over a few small synthetic scans
- **Prior decisions:** DATA-2 budgets, to be confirmed with real art: card images average ≤ 60 KB, thumbnails ≤ 6 KB, a deck ≤ 5 MB.
- **State of the world:** `validate` exists from #20.

### Verify first

The spec marks these *verify*. Check them against Apple's documentation or a device, record the finding in the PR, and correct the spec if it was wrong.

- Which watch display is largest among supported models, to fix the target resolution.

## Output Format

One pull request containing:

- [ ] The `build` command and its tests
- [ ] A documented, pinned choice of HEIC encoder that runs on macOS (and Linux if possible)
- [ ] A budget report format the archive guard can reuse
- [ ] No drive-by changes unrelated to the goal

## Examples

```text
$ scripts/deck build scans/waite-smith-1909 Decks/waite-smith-1909
cards   78  avg 54.2 KB  max 71.0 KB
thumbs  78  avg  5.1 KB  max  6.0 KB
deck    4.62 MB / 5.00 MB budget  OK
```

## Constraints

**Scope fence:** No real scans are committed here; real art is #25.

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
- [ ] Conventional Commit messages; the PR body has `Refs #6` and `Closes #21`
- [ ] The latest Claude review `Verdict:` on HEAD is `LGTM` (once the review workflow is installed, ADR-0008)
