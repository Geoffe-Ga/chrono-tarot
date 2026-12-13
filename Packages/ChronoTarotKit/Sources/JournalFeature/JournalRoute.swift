public import Foundation

/// A page the Journal pushes onto its stack, past the list of draws
/// (ARCH-11).
public enum JournalRoute: Hashable, Sendable {
  /// The detail of the entry with this id (FR-JRN-3).
  case entry(UUID)
}
