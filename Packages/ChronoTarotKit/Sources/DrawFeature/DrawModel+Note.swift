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

    editorsOpened += 1
    noteEditor = NoteTarget(number: editorsOpened, entryID: entryID, note: revealedNote)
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

  /// Shows `note`, as the editor open on `target` saved it, if that entry's
  /// card is still on show, closes that editor, and counts the save, for its
  /// haptic and the Journal's reload. A save that lands after another card
  /// was drawn changes nothing on show, and an editor opened since, even on
  /// the same card, stays open with its draft (re: #235).
  func noteSaved(_ note: String?, from target: NoteTarget) {
    savedNotes += 1
    keep(note, savedForEntry: target.entryID)
    if noteEditor?.id == target.id {
      noteEditor = nil
    }
  }

  /// Shows `note`, as the Journal's editor saved it on the entry `id`, if
  /// that entry's card is on show, and on today's card if it is still being
  /// read (re: #240). It is no save of Draw's, so it counts nothing and
  /// closes no editor.
  func noteSavedInJournal(_ note: String?, forEntry id: UUID) {
    keep(note, savedForEntry: id)
  }

  /// Shows `note` if the card on show is the entry `id`'s, and remembers it
  /// against a read of today's card that began before it was saved.
  private func keep(_ note: String?, savedForEntry id: UUID) {
    notesSaved.updateValue(note, forKey: id)
    if revealedEntryID == id {
      revealedNote = note
    }
  }
}
