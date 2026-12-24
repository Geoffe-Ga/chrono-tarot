/// One deck as the catalog lists it (FR-DECK-1): what it is called, whether
/// the wearer owns it, and whether it is the active one.
public struct CatalogDeck: Hashable, Sendable, Identifiable {
  // MARK: Lifecycle

  /// The deck with identifier `id`, called `name`.
  public init(id: String, name: String, isOwned: Bool, isActive: Bool) {
    self.id = id
    self.name = name
    self.isOwned = isOwned
    self.isActive = isActive
  }

  // MARK: Public

  /// The deck's identifier, from its manifest.
  public let id: String

  /// The deck's name, from its manifest.
  public let name: String

  /// Whether the wearer owns it: a free deck always (IAP-7), and a premium
  /// deck once it is bought.
  public let isOwned: Bool

  /// Whether it is the deck the app shows and draws from. At most one deck
  /// is, and only an owned one.
  public let isActive: Bool
}
