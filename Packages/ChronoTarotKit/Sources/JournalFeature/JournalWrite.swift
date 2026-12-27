public import Foundation

/// A write to the journal the Journal area runs in its view's task
/// (ARCH-8): a delete, or the count a delete-all confirmation states.
public enum JournalWrite: Hashable, Sendable {
  /// Delete the entries with these ids, by swipe or from detail.
  case delete(Set<UUID>)

  /// Delete the entries chosen in selection mode, then stop choosing.
  case deleteSelected(Set<UUID>)

  /// Delete every entry.
  case deleteAll

  /// Count every entry, to ask whether to delete them all.
  case countAll

  // MARK: Internal

  /// This write with the entries of `earlier` added, when both delete
  /// entries by id, so one line reports both; otherwise this write alone.
  func joined(with earlier: JournalWrite?) -> JournalWrite {
    guard case let .delete(ids) = self, case let .delete(others) = earlier else {
      return self
    }

    return .delete(ids.union(others))
  }
}
