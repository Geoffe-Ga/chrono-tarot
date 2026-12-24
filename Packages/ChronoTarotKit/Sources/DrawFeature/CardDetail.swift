import DrawService
public import Foundation
public import TarotCore

/// What the Draw area knows about the card it drew: what the reveal shows and
/// what card detail shows (FR-DRAW-5, FR-DRAW-6).
public struct CardDetail: Hashable, Sendable {
  // MARK: Lifecycle

  /// The detail of `draw`, lying the way it was drawn.
  init(draw: CardDraw) {
    let chosen = draw.card.meaning(draw.orientation)
    self.name = draw.card.name
    self.spokenName = draw.card.spokenName
    self.deckName = draw.deckName
    self.orientation = draw.orientation
    self.meaning = chosen.text
    self.keywords = chosen.keywords
    self.imageURL = draw.imageURL
    self.aspectRatio = Double(draw.aspectRatio.width) / Double(draw.aspectRatio.height)
  }

  // MARK: Public

  /// The name the card goes by: its title, else its numeral, else its position.
  public let name: String

  /// The name VoiceOver reads: the title, or, for a card the deck prints
  /// untitled, its position's name rather than the numeral it shows
  /// (docs/SPEC.md 8.5).
  public let spokenName: String

  /// The name of the deck it was drawn from.
  public let deckName: String

  /// Which way up it was drawn: upright unless reversals are on (FR-DRAW-3).
  public let orientation: Orientation

  /// The meaning for that orientation.
  public let meaning: String

  /// The keywords for that orientation.
  public let keywords: [String]

  /// The file of the card's art.
  public let imageURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double

  // MARK: Internal

  /// Whether the card lies reversed, so its art is shown turned.
  var isReversed: Bool {
    orientation == .reversed
  }

  /// The orientation's line in DrawFeature's catalog.
  var orientationCopy: DrawCopy {
    Self.copy(for: orientation)
  }

  /// VoiceOver's label for the card: its spoken name, orientation and deck
  /// (A11Y-1).
  var accessibilityLabel: String {
    accessibilityLabel(format: DrawCopy.cardLabel.string)
  }

  /// The line that names `orientation`.
  static func copy(for orientation: Orientation) -> DrawCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }

  /// The card's label laid out by `format`, whose three placeholders take
  /// its spoken name, orientation and deck, in that order.
  func accessibilityLabel(format: String) -> String {
    String(format: format, spokenName, orientationCopy.string, deckName)
  }
}
