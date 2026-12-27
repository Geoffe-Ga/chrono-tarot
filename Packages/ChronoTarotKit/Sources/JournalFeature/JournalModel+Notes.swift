public import Foundation
import Journal

/// Notes in the Journal (FR-JRN-4): entry detail opens the one note editor,
/// and a note saved there shows at once in the list and in the detail, even
/// for an entry past the reload's window (re: #40, PR #189 review).
public extension JournalModel {
  /// Opens the note editor on the entry with `id`, from its note as the
  /// Journal holds it. It does nothing for an entry neither loaded nor
  /// opened.
  func editNote(_ id: UUID) {
    guard let entry = entry(id) else {
      return
    }

    editorsOpened += 1
    let number = editorsOpened
    noteEditor = NoteEditorModel(
      store: store,
      entryID: id,
      note: entry.note,
      announce: announce,
      onSaved: { [weak self] in self?.noteSaved($0, fromEditor: number) },
    )
  }

  /// Shows `entry`, as the store saved it, wherever the Journal shows it,
  /// closes the editor that saved it, the one opened `number`th, and counts
  /// the save for its haptic. The save may land after that editor was
  /// dismissed, and an editor opened since, even on the same entry, stays
  /// open with its draft (re: #235). A read under way goes on, since it may
  /// bring in a new draw, and keeps this note.
  internal func noteSaved(_ entry: JournalEntry, fromEditor number: Int) {
    notesSaved[entry.id] = entry
    list(entries.map { $0.id == entry.id ? entry : $0 })
    if opened[entry.id] != nil {
      opened[entry.id] = entry
    }
    if number == editorsOpened {
      noteEditor = nil
    }
    noteSaves += 1
    onNoteSaved(entry)
  }

  /// `read`, what the last read begun answered, with each entry whose note
  /// was saved since that read began as it was saved: the read may have
  /// reached the store before the save did (re: #233).
  internal func keepingSavedNotes(_ read: [JournalEntry]) -> [JournalEntry] {
    read.map { notesSaved[$0.id] ?? $0 }
  }
}
