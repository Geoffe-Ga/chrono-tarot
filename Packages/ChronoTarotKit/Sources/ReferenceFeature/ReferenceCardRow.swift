import DeckLibrary
public import Foundation
public import TarotCore

// MARK: - ReferenceCardRow

/// A card as a group's list shows it (FR-REF-2): its name beside its
/// thumbnail. A row is only ever given the thumbnail, never the full image,
/// so a list decodes no full-size art (NFR-3).
public struct ReferenceCardRow: Hashable, Sendable, Identifiable {
  // MARK: Public

  /// Which card it is.
  public let position: CardPosition

  /// The name the card goes by.
  public let name: String

  /// The name VoiceOver reads: the title, or, for a card the deck prints
  /// untitled, its position's name rather than the numeral it shows
  /// (docs/SPEC.md 8.5).
  public let spokenName: String

  /// The file of the card's thumbnail, `thumbs/<position>.heic`.
  public let thumbnailURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double

  public var id: CardPosition {
    position
  }

  // MARK: Internal

  /// The row's identifier for UI tests: `reference.card.<position>`.
  var identifier: String {
    "reference.card.\(position.rawValue)"
  }
}

extension ReferenceCardRow {
  /// `card` as a row shows it, with its thumbnail from `images`, or `nil` if
  /// they name none because the wearer may not see it (IAP-8). Every row is
  /// made here, so a card whose art is withheld is on no list.
  init?(card: ResolvedCard, images: DeckImages, aspectRatio: AspectRatio) {
    guard let thumbnailURL = images.url(.thumbnail, at: card.position) else {
      return nil
    }

    self.init(
      position: card.position,
      name: card.name,
      spokenName: card.spokenName,
      thumbnailURL: thumbnailURL,
      aspectRatio: aspectRatio.widthOverHeight,
    )
  }
}
