import Foundation
import Journal

/// A row of the Journal's list: an entry, or the line under it that says it
/// could not be deleted.
///
/// The line is a row of its own rather than a part of the entry's, because a
/// `List` scrolls to rows alone, and an entry's row with the line in it can be
/// taller than the screen at the largest text sizes. Each item is one row, so
/// the list can count its rows without building them all.
enum JournalListItem: Identifiable, Hashable {
  case entry(JournalEntry)
  case failure(UUID)

  // MARK: Internal

  /// What tells an entry's row from the line under it.
  enum Identity: Hashable {
    case entry(UUID)
    case failure(UUID)
  }

  var id: Identity {
    switch self {
    case let .entry(entry): .entry(entry.id)
    case let .failure(id): .failure(id)
    }
  }

  /// The rows of `entries`, in their order, with a line under each whose id is
  /// in `failed`.
  static func items(_ entries: [JournalEntry], failed: Set<UUID>) -> [JournalListItem] {
    entries.flatMap { entry in
      failed.contains(entry.id) ? [.entry(entry), .failure(entry.id)] : [.entry(entry)]
    }
  }
}
