import Foundation

/// A deck the wearer does not own, as Reference's first page lists it
/// (FR-REF-8): its name, and how many preview cards it shows.
public struct ReferenceLockedDeck: Hashable, Sendable, Identifiable {
  // MARK: Public

  /// The deck's identifier.
  public let id: String

  /// The deck's name.
  public let name: String

  /// How many preview cards it shows.
  public let count: Int

  // MARK: Internal

  /// The row's identifier for UI tests: `reference.locked.<deck>`.
  var identifier: String {
    "reference.locked.\(id)"
  }

  /// How many preview cards it shows, in words, as the catalog's plural
  /// puts it.
  var countLine: String {
    String.localizedStringWithFormat(ReferenceCopy.previewCount.string, count)
  }
}
