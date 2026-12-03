public import Foundation

// MARK: - DeckManifest

/// A deck pack's `deck.json`, decoded (docs/SPEC.md 8.3).
///
/// Decoding checks the structure that `schemas/deck.schema.json` defines.
/// The content rules of docs/SPEC.md 8.5 are checked when the deck is
/// resolved (``ResolvedDeck``).
public struct DeckManifest: Hashable, Sendable {
  /// The deck's stable identifier, such as `waite-smith-1909`.
  public let id: String

  /// The deck's display name.
  public let name: String

  /// Whether the deck is free or premium.
  public let access: DeckAccess

  /// The proportions of the card art.
  public let aspectRatio: AspectRatio

  /// The deck's colours.
  public let theme: DeckTheme

  /// The deck's name for each group.
  public let groups: GroupNames

  /// The cards the deck shows when it is previewed, in order.
  public let previewCards: [CardPosition]

  /// Where the art came from and why it may be sold.
  public let provenance: DeckProvenance

  /// The deck's overrides of the base text. A card with no entry inherits everything.
  public let cards: [CardPosition: CardOverride]

  /// Decodes a `deck.json`.
  ///
  /// - Throws: ``DeckDecodingError`` if the file breaks the deck contract.
  public static func decode(from data: Data) throws(DeckDecodingError) -> Self {
    try JSONDocument.decode(ManifestDocument.self, from: data).manifest
  }
}
