public import Foundation

/// A page the Journal pushes onto its stack, past the list of draws
/// (ARCH-11).
public enum JournalRoute: Hashable, Sendable {
  /// The detail of the entry with this id (FR-JRN-3).
  case entry(UUID)

  // MARK: Internal

  /// The ids of the entries whose details are on `path` but not in
  /// `shown`, in path order.
  static func entries(on path: [Self], notIn shown: Set<UUID>) -> [UUID] {
    path.compactMap { route in
      switch route {
      case let .entry(id): shown.contains(id) ? nil : id
      }
    }
  }

  /// `path` without the details of entries `keep` does not keep.
  static func keeping(_ path: [Self], where keep: (UUID) -> Bool) -> [Self] {
    path.filter { route in
      switch route {
      case let .entry(id): keep(id)
      }
    }
  }
}
