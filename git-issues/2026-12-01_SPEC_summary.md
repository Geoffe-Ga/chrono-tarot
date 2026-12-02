# ChronoTarot SPEC decomposition (2026-12-01)

Source: [`docs/SPEC.md`](../docs/SPEC.md), status *Ready for decomposition*, with ADR-0001 to ADR-0008.

ChronoTarot is a watch-only tarot app: a fast card reference for people reading with a physical deck, and a cryptographically secure draw with a private journal for people without one. It is offline, has no companion app, and sells extra public-domain decks as bundled in-app purchases.

The decomposition follows the outline in spec section 16. Each epic starts with its skeleton, so the app stays demoable after every merge.

| # | Epic | Issues | Sequencing |
| --- | --- | --- | --- |
| 1 | Walking skeleton | 5 | Blocks every other epic. Epic 8's skeleton may start once issue 2 (CI) lands. |
| 2 | Decks and content | 8 | Starts after Epic 1. Issue 5 (`DeckLibrary`) unblocks Epics 3 and 4. The content issues (6–8) can run in parallel with Epics 3–5 because text and art are data. |
| 3 | Draw | 6 | Starts after Epic 2 issue 5. Runs in parallel with Epics 4 and 5. Issue 6 also waits on Epic 5 issue 1. |
| 4 | Reference | 5 | Starts after Epic 2 issue 5. Runs in parallel with Epics 3 and 5. |
| 5 | Journal | 6 | Starts after Epic 1. Issue 1 must land before Epic 3 issue 6 (save failure) and Epic 7. |
| 6 | Premium decks | 7 | Starts after Epics 2, 3, and 4 have landed their skeletons. |
| 7 | System surfaces | 7 | Starts after Epic 3 issue 1 and Epic 5 issue 1. Issue 4 (moon phase) can start any time after Epic 1. |
| 8 | Release | 7 | Issue 1 can start after Epic 1. The rest follow Epics 2–7. |

**Totals:** 8 epics and 51 child issues.

## Open items carried into issues, not answered here

- Bundle identifiers (§5) block Epic 1 issue 1 and are labelled `needs-owner`.
- A new App Store record (REL-3), the paid-apps agreement, a lawyer's rights confirmation, and the licence are in Epic 8 issue 6.
- Each *verify* item in the spec is assigned to the first issue that needs it and labelled `needs-verification`.

## Files

- `EPIC_NN_<slug>.md`: epic bodies
- `EPIC_NN_ISSUE_MM_<slug>.md`: child issue bodies, each a six-part prompt
- `filing-manifest.json`: the titles and labels used to file them
- Each file's first line is its title as a heading; the filed issue body is everything after it.
- The placeholders `7` and `27` were replaced with real issue numbers when the issues were filed.
