# ADR-0026: Draw edits notes through the Journal's editor, which AppShell hands in

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-12 |
| **Decided by** | The implementer of #40 and #41, recorded for the owner |

## Context

Issue #40 makes the note on a journal entry addable, editable and deletable (FR-JRN-4), from the Journal's entry detail and from Draw's card detail (FR-DRAW-6). Issue #41 deletes entries by swipe, by selection and all at once (FR-JRN-5 to FR-JRN-7). Four facts constrain how.

1. **Draw cannot reach the journal.** Section 9.2 lets `DrawFeature` import `TarotCore`, `DesignSystem` and service protocols. Its one service edge is `DrawService` (ADR-0012), and ARCH-1 forbids it to import `JournalFeature`. Before this change a draw did not even say which journal entry it had been saved as.
2. **The note rules must hold for every caller.** FR-JRN-4 limits a note to 500 characters, trimmed, with control characters removed and blank lines collapsed. Two editors, or a later intent, must not each clean a note their own way.
3. **The store had no write but `append`.** `JournalStore` could append, list and page. Nothing set a note, deleted, counted, or read only the entries a caller named, so the Journal's gone-detail check read the whole journal (#182).
4. **Every write reports failure (FR-JRN-9),** and SwiftData writes each go in a context of their own with one save, so a failed save leaves nothing pending (ADR-0024).

## Decision

- **The store owns the note rules.** `JournalStore` gains `setNote(_:forEntry:)`, which cleans the note with TarotCore's `NoteSanitizer` and returns the saved entry, or throws `JournalError.missing` for an entry it does not hold; `delete(_:)` and `deleteAll()`; `count()`, for the delete-all confirmation; and `holding(_:)`, which reads only the entries with the ids given, through an `ids.contains` predicate. Every conformer implements them, and one contract test runs against both real stores. Deletes fetch and then delete in one save, with no batch delete, so the change needs no new store option.
- **A saved draw names its entry.** `CardDraw.entryID` is the id the draw was saved as, or `nil` when the save failed. Draw keeps it beside the revealed card, not in `CardDetail`, so a repeated card the same way up is still the same card on screen (RNG-4).
- **One editor, JournalFeature's.** `NoteEditorModel` and `NoteEditorScreen` write through `JournalStore`. The Journal presents the editor from entry detail. Draw presents it over card detail as a `NoteTarget` value (ARCH-11), and `DrawView` takes the screen as a second builder, `noteEditor`, beside `settings`. AppShell builds it from `CompositionRoot.noteEditor(for:saved:)` on the one store, and the editor hands the saved note back to Draw, which shows it and counts the save so the Journal reloads.
- **The Journal reads only what it names.** The check that pops a detail whose entry is gone, and refreshes an opened entry whose note changed, uses `holding(_:)` instead of `entries()` (re: #182).

## Options considered

- **The Journal's editor, handed in by AppShell (chosen).** One editor and one write path. Draw gains no service edge and imports no journal type, and the composition is visible in one place, as Settings already is.
- **A `DrawService` method to set a note.** Draw already depends on `DrawService`, so no builder is needed. But the draw service would grow a second job, the editor's draft, remaining count and failure lines would be written twice, and the Journal's editor would still need its own path.
- **A note-writing protocol owned by DrawFeature, with an adapter in AppShell.** No new edge, but the adapter's logic would sit in AppShell, which the coverage gate does not measure (QE-9), and the editor would still be written twice. ADR-0021 and ADR-0025 turned down the same shape.
- **Each editor cleans its own note.** No store change, but the limit would hold only for the callers that remember it.

## Consequences

- `DrawView` has two generic parameters. Tests and previews that show no editor use the initializer without `noteEditor`.
- Every new `JournalStore` conformer must implement the five operations, and the contract test catches one that drifts.
- A note saved from Draw for a card no longer on show changes nothing on screen, but still reloads the Journal.
- One note has two editors, Draw's card detail and the Journal's entry detail, each opened on its own copy. So that neither puts back text the other replaced, the editor reads the stored note through `holding(_:)` as it opens, keeping a draft the wearer has already changed, and Draw reads its card's note again whenever its page comes back on screen. Two editors open at once on two pages is still last-write-wins.
- The later ADRs planned for #50 and #54 take the next numbers after this one.
