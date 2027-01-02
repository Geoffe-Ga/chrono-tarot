import Foundation
import Journal

/// What the Journal says when a delete, the count before one, or Select All
/// fails, and where (FR-JRN-9, UX-5). The line stays until the wearer asks for another
/// delete, or a load works.
extension JournalModel {
  /// The line saying what failed: the count before Delete All, Select All, or
  /// a delete. The first two deleted nothing, so neither ever reads as a failed
  /// delete.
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

  /// Where the line at the top of the list says it, or `nil` for no such line:
  /// for a button that is not in the list, which the toolbar or the bar at the
  /// foot holds, and for an entry the list does not hold.
  var failurePlaceAtTop: JournalFailurePlace? {
    [.top, .control(.select), .control(.selectAll), .control(.deleteSelected)].first { failureLine(at: $0) != nil }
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
    switch write {
    case .countAll: .countFailed
    case .chooseAll: .selectAllFailed
    case .delete,
         .deleteAll,
         .deleteSelected: .deleteFailed
    }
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
    case .chooseAll,
         .countAll,
         nil:
      false
    }
  }

  // MARK: Private

  /// Where the list says that `write` failed: a count under Delete All, which
  /// asked for it. The wearer can stop choosing while a write runs, which takes
  /// its button away, and is then told for Select. A Select All is called off
  /// by that, so it fails only while choosing.
  private func places(of write: JournalWrite) -> Set<JournalFailurePlace> {
    switch write {
    case .deleteSelected:
      [.control(isSelecting ? .deleteSelected : .select)]
    case .countAll,
         .deleteAll:
      [.control(isSelecting ? .deleteAll : .select)]
    case .chooseAll:
      [.control(.selectAll)]
    case let .delete(ids):
      Set(ids.map { id in entries.contains { $0.id == id } ? .row(id) : .top })
    }
  }
}
