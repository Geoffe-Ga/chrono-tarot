# epic: Journal

## Epic Summary

Replace the in-memory journal with a versioned SwiftData store in the App Group and build the private record of draws: day grouping that survives travel, paging to 5,000 entries, entry detail from snapshots, notes, the three delete flows, and a store that never destroys the wearer's data.

## Scope

**In scope:**

- SwiftData `VersionedSchema` v1, `SchemaMigrationPlan`, actor `JournalStore` in the App Group (DATA-4)
- `JournalFeature` model and views: list, day groups, paging, detail, notes, deletes, empty state
- Failure reporting for every write (FR-JRN-9) and store-open failure (NFR-9)

**Out of scope:**

- Sync between devices (a default non-goal, §15)
- Card-of-the-day entries' moon stamp (Epic 7)

## Success Criteria

The epic is done when:

- [ ] Draws persist across launches in the App Group store
- [ ] The list stays smooth with 5,000 entries
- [ ] No write fails silently, and an unopenable store is kept, reported, and never reset
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #37 tracer-skeleton: feat(journal): persist draws in a versioned SwiftData store in the App Group
- [ ] #38 core: feat(journal): group entries by local day and page the list to 5,000 entries
- [ ] #39 core: feat(journal): show entry detail from its snapshot, with a placeholder when art is gone
- [ ] #40 core: feat(journal): add, edit, and delete notes with sanitizing and privacy
- [ ] #41 core: feat(journal): delete by swipe, by selection, and all at once; explain an empty journal
- [ ] #42 edges: feat(journal): report every failed write and never reset an unopenable store

## Sequencing Notes

Starts after Epic 1. Issue 1 must land before Epic 3 issue 6 (save failure) and Epic 7.

## SPEC Reference

`docs/SPEC.md`: §7.3 Journal; §8.6 The journal; NFR-8, NFR-9; §2.3 defects
