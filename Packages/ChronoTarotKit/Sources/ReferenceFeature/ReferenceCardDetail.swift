import DeckLibrary
public import Foundation
public import TarotCore

// MARK: - ReferenceCardDetail

/// What Reference's card detail shows (FR-REF-3, FR-REF-4): the art, the
/// name, the way the card lies, the numeral when the deck gives one, the
/// group's name, and both meanings with their keywords, the one for the way
/// the card lies first.
public struct ReferenceCardDetail: Hashable, Sendable {
  // MARK: Public

  /// Which card it is.
  public let position: CardPosition

  /// The name the card goes by: its title, else its numeral, else its position.
  public let name: String

  /// The name VoiceOver reads: the title, or, for a card the deck prints
  /// untitled, its position's name rather than the numeral it shows
  /// (docs/SPEC.md 8.5).
  public let spokenName: String

  /// The numeral the deck prints on it, or `nil` if it prints none, as for
  /// the minor cards.
  public let numeral: String?

  /// The deck's name for the card's group.
  public let groupName: String

  /// Which way up the card lies: upright when it opens, until it is flipped.
  public let orientation: Orientation

  /// The meanings, in the order they are shown: the one for ``orientation``
  /// first, then the other.
  public let meanings: [ReferenceMeaning]

  /// The file of the card's full image, `cards/<position>.heic`.
  public let imageURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double

  /// Whether the art lies reversed, turned a half turn.
  public var isReversed: Bool {
    orientation == .reversed
  }

  // MARK: Internal

  /// The word for the way the card lies, never shown by colour alone (A11Y-4).
  var orientationCopy: ReferenceCopy {
    .orientation(orientation)
  }

  /// What VoiceOver reads for the heading: the spoken name and the way the
  /// card lies, "The Tower, Reversed". Reference always shows the active deck, so
  /// it does not name it (assumed default on #33).
  var accessibilityLabel: String {
    accessibilityLabel(format: ReferenceCopy.cardLabel.string)
  }

  /// The heading's label laid out by `format`, whose two placeholders take
  /// the spoken name and then the orientation.
  func accessibilityLabel(format: String) -> String {
    String(format: format, spokenName, orientationCopy.string)
  }
}

extension ReferenceCardDetail {
  /// The detail of `card`, in the group its deck calls `groupName`, lying
  /// `orientation`, with its art from `images`, or `nil` if they name none
  /// because the wearer may not see it (IAP-8).
  init?(
    card: ResolvedCard,
    groupName: String,
    orientation: Orientation,
    images: DeckImages,
    aspectRatio: AspectRatio,
  ) {
    guard let imageURL = images.url(.card, at: card.position) else {
      return nil
    }

    self.init(
      position: card.position,
      name: card.name,
      spokenName: card.spokenName,
      numeral: card.numeral,
      groupName: groupName,
      orientation: orientation,
      meanings: ReferenceMeaning.both(of: card, leading: orientation),
      imageURL: imageURL,
      aspectRatio: aspectRatio.widthOverHeight,
    )
  }
}
