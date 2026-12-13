public import Foundation

/// The note on the card on show (FR-DRAW-6, FR-JRN-4): card detail shows
/// it, and Add Note or Edit Note opens the note editor over detail, for a
/// card that was saved. The editor writes the note; Draw only presents it
/// and shows what it saved, so the feature never imports the journal
/// (ARCH-1, docs/adr/0026).
public extension DrawModel {
  /// Whether card detail's note action works: the card on show was saved,
  /// so it has an entry to note.
  var canEditNote: Bool {
    revealedEntryID != nil
  }

  /// Opens the note editor on the card on show, if it was saved and its
  /// detail shows.
  func editNote() {
    guard let entryID = revealedEntryID, case .cardDetail = destination else {
      return
    }

    noteEditor = NoteTarget(entryID: entryID, note: revealedNote)
  }

  /// Shows `note` as the note of the entry `id` as the journal holds it
  /// now, if that entry's card is on show: a note edited in the Journal shows
  /// here when Draw comes back on screen (re: PR #198 review). It is no save
  /// of Draw's, so it counts nothing.
  func noteRead(_ note: String?, forEntry id: UUID) {
    guard revealedEntryID == id else {
      return
    }

    revealedNote = note
  }

  /// Shows `note` as the note of the entry `id`, as the editor saved it, if
  /// that entry's card is still on show, closes its editor, and counts the
  /// save, for its haptic and the Journal's reload. A save that lands after
  /// another card was drawn changes nothing on show.
  func noteSaved(_ note: String?, forEntry id: UUID) {
    savedNotes += 1
    guard revealedEntryID == id else {
      return
    }

    revealedNote = note
    noteEditor = nil
  }
}
