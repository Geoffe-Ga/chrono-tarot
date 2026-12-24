public import Foundation
public import Journal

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

    noteEditor = NoteEditorModel(
      store: store,
      entryID: id,
      note: entry.note,
      announce: announce,
      onSaved: { [weak self] in self?.noteSaved($0) },
    )
  }

  /// Shows `entry`, as the store saved it, wherever the Journal shows it,
  /// closes the editor, and counts the save for its haptic.
  func noteSaved(_ entry: JournalEntry) {
    if let index = entries.firstIndex(where: { $0.id == entry.id }) {
      entries[index] = entry
      days = JournalDay.group(entries, calendar: calendar)
    }
    if opened[entry.id] != nil {
      opened[entry.id] = entry
    }
    noteEditor = nil
    noteSaves += 1
  }
}
