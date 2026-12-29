import Foundation
import Journal

/// What the Journal says when a delete, or the count before one, fails, and
/// where (FR-JRN-9, UX-5). The line stays until the wearer asks for another
/// delete, or a load works.
extension JournalModel {
  /// The line saying what failed: the count before Delete All, or a
  /// delete. A failed count deleted nothing, so it never reads as a
  /// failed delete.
  var writeFailureCopy: JournalCopy? {
    failedWrite.map { Self.announcement(of: $0).copy }
  }

  /// The entries whose rows say that they could not be deleted.
  var failedRows: Set<UUID> {
    guard case let .delete(ids) = failedWrite else {
      return []
    }

    return ids
  }

  /// The buttons under the last day, from the top: Select, or while choosing,
  /// the two deletes and Done.
  var controls: [JournalControl] {
    isSelecting ? [.deleteSelected, .deleteAll, .selectDone] : [.select]
  }

  /// The button whose delete or count failed, which the line comes right under, or
  /// `nil` while there is no such line.
  var failedControl: JournalControl? {
    controls.first { failureLine(at: .control($0)) != nil }
  }

  /// Where to scroll the list as a write fails, or `nil` to leave it: a
  /// delete of an entry the list does not hold is told at the top, and one
  /// told on an entry's page must not move the list under it. Of two deletes
  /// that failed together, the later one's.
  var failureToReveal: JournalFailurePlace? {
    guard path.isEmpty, let lastFailedWrite else {
      return nil
    }

    return places(of: lastFailedWrite).first { $0 != .top }
  }

  /// What VoiceOver reads out as `write` fails.
  static func announcement(of write: JournalWrite) -> JournalAnnouncement {
    write == .countAll ? .countFailed : .deleteFailed
  }

  /// The line the list shows at `place`, or `nil` for none.
  func failureLine(at place: JournalFailurePlace) -> JournalCopy? {
    guard let failedWrite, places(of: failedWrite).contains(place) else {
      return nil
    }

    return writeFailureCopy
  }

  /// Whether the last write was a delete of the entry with `id` that
  /// failed, so its detail, which stays shown, says so.
  func deleteFailed(for id: UUID) -> Bool {
    switch failedWrite {
    case let .delete(ids),
         let .deleteSelected(ids):
      ids.contains(id)
    case .deleteAll:
      true
    case .countAll,
         nil:
      false
    }
  }

  // MARK: Private

  /// Where the list says that `write` failed: a count under Delete All, which
  /// asked for it. The wearer can stop choosing while a write runs, and Select
  /// is then where its button was.
  private func places(of write: JournalWrite) -> Set<JournalFailurePlace> {
    switch write {
    case .deleteSelected:
      [.control(isSelecting ? .deleteSelected : .select)]
    case .countAll,
         .deleteAll:
      [.control(isSelecting ? .deleteAll : .select)]
    case let .delete(ids):
      Set(ids.map { id in entries.contains { $0.id == id } ? .row(id) : .top })
    }
  }
}
