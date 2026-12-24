public import Foundation

/// A delete the Journal asks the wearer to confirm, stating the count
/// (FR-JRN-6, FR-JRN-7).
public enum JournalConfirmation: Hashable, Sendable {
  /// Delete the entries chosen in selection mode.
  case selected(Set<UUID>)

  /// Delete every entry: `count` is all the journal holds, not only those
  /// loaded, as the store counted them.
  case all(count: Int)

  /// Delete the entry whose detail shows.
  case entry(UUID)

  // MARK: Internal

  /// The question asked, its count formatted for the locale (NFR-7).
  var question: String {
    switch self {
    case let .selected(ids): JournalCopy.confirmDeleteSelected.counting(ids.count)
    case let .all(count): JournalCopy.confirmDeleteAll.counting(count)
    case .entry: JournalCopy.confirmDeleteSelected.counting(1)
    }
  }
}
