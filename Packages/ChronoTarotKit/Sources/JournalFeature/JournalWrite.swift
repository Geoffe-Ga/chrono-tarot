public import Foundation

/// A write to the journal the Journal area runs in its view's task
/// (ARCH-8): a delete, the count a delete-all confirmation states, or the read
/// that answers Select All, which change nothing but wait their turn alike.
public enum JournalWrite: Hashable, Sendable {
  /// Delete the entries with these ids, by swipe or from detail.
  case delete(Set<UUID>)

  /// Delete the entries chosen in selection mode, then stop choosing.
  case deleteSelected(Set<UUID>)

  /// Delete every entry.
  case deleteAll

  /// Count every entry, to ask whether to delete them all.
  case countAll

  /// Read which entries the journal holds, to choose them all (re: #279).
  /// `choice` is how often the choice had changed when it was asked for
  /// (``JournalModel/changeAll()``).
  case chooseAll(choice: Int)

  // MARK: Internal

  /// Whether it deletes entries, so the Journal must be read again after it.
  var isDelete: Bool {
    switch self {
    case .delete,
         .deleteAll,
         .deleteSelected: true
    case .chooseAll,
         .countAll: false
    }
  }

  /// This write with the entries of `earlier` added, when both delete
  /// entries by id, so one line reports both; otherwise this write alone.
  func joined(with earlier: JournalWrite?) -> JournalWrite {
    guard case let .delete(ids) = self, case let .delete(others) = earlier else {
      return self
    }

    return .delete(ids.union(others))
  }
}
