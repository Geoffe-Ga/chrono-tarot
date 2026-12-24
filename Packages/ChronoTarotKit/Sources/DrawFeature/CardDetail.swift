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
    self.aspectRatio = Self.widthOverHeight(draw.aspectRatio)
    self.stamp = nil
  }

  /// The detail of `card`, a card of the day, stamped with its moon phase.
  /// If its deck is no longer available it has no art and no keywords, and
  /// keeps the words the journal saved (FR-JRN-10).
  init(daily card: DailyCard) {
    self.name = card.name
    self.spokenName = card.spokenName
    self.deckName = card.deckName
    self.orientation = card.orientation
    self.meaning = card.meaning
    self.keywords = card.deck?.keywords ?? []
    self.imageURL = card.deck?.imageURL
    self.aspectRatio = card.deck.map { Self.widthOverHeight($0.aspectRatio) } ?? Self.tallCard
    self.stamp = card.moonPhase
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

  /// The file of the card's art, or `nil` when its deck is no longer
  /// available.
  public let imageURL: URL?

  /// The art's width over its height.
  public let aspectRatio: Double

  /// The moon's phase on the day it was drawn, for a card of the day, or
  /// `nil` for an ordinary draw, which carries no stamp (FR-DAY-4).
  public let stamp: MoonPhase?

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
  /// (A11Y-1), and for a card of the day, that it is one, and its stamp.
  var accessibilityLabel: String {
    accessibilityLabel(format: (stamp == nil ? DrawCopy.cardLabel : .dailyCardLabel).string)
  }

  /// The line that names `orientation`.
  static func copy(for orientation: Orientation) -> DrawCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }

  /// The card's label laid out by `format`, whose placeholders take its
  /// spoken name, orientation, deck and, for a card of the day, the name of
  /// its moon phase, in that order.
  func accessibilityLabel(format: String) -> String {
    String(
      format: format,
      spokenName,
      orientationCopy.string,
      deckName,
      stamp.map { DrawCopy.moonPhase($0).string } ?? "",
    )
  }

  // MARK: Private

  /// The shape of a card whose deck, and so whose shape, is not known: a
  /// tall card's, as the Journal's placeholders have.
  private static let tallCard = 11.0 / 19.0

  private static func widthOverHeight(_ ratio: AspectRatio) -> Double {
    Double(ratio.width) / Double(ratio.height)
  }
}
