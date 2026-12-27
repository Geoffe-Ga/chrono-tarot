public import DeckStore
public import TarotCore

/// What a deck shows a wearer who does not own it (FR-DECK-3, FR-REF-8,
/// IAP-8): its name, what it is, its preview cards and what it is sold as.
///
/// It holds the preview cards and no other, and its images name no other
/// card's file, so a screen handed one cannot show more of the deck
/// (docs/adr/0035).
public struct DeckPreview: Hashable, Sendable, Identifiable {
  // MARK: Lifecycle

  /// What `deck` shows before it is bought, with `images`, which name its
  /// preview cards' files.
  init(deck: ResolvedDeck, images: DeckImages) {
    let manifest = deck.manifest
    self.id = manifest.id
    self.name = manifest.name
    self.summary = manifest.provenance.work
    self.groups = manifest.groups
    self.aspectRatio = manifest.aspectRatio
    self.cards = manifest.previewCards.map(deck.card)
    self.images = images
    self.product =
      switch manifest.access {
      case .free: nil
      case let .premium(productID): DeckProduct(deckID: manifest.id, productID: productID)
      }
  }

  // MARK: Public

  /// The deck's identifier.
  public let id: String

  /// The deck's name.
  public let name: String

  /// What the deck is, in the words of its provenance: who made it, and when
  /// it was first published.
  public let summary: String

  /// The deck's name for each group.
  public let groups: GroupNames

  /// The proportions of the card art.
  public let aspectRatio: AspectRatio

  /// The preview cards, in the manifest's order.
  public let cards: [ResolvedCard]

  /// Where the preview cards' images are.
  public let images: DeckImages

  /// What the deck is sold as, or `nil` for a free deck.
  public let product: DeckProduct?
}
