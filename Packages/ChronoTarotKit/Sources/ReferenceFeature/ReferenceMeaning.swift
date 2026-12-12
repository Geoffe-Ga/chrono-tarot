public import TarotCore

/// One of a card's two meanings, with the heading that names its orientation
/// in words, never by colour alone (A11Y-4).
public struct ReferenceMeaning: Hashable, Sendable, Identifiable {
  // MARK: Public

  /// Which way up the card lies for this meaning.
  public let orientation: Orientation

  /// The meaning.
  public let text: String

  /// Its keywords.
  public let keywords: [String]

  public var id: Orientation {
    orientation
  }

  // MARK: Internal

  /// The heading over the meaning: "Upright" or "Reversed".
  var heading: ReferenceCopy {
    .orientation(orientation)
  }

  /// The section's identifier for UI tests:
  /// `reference.detail.meaning.upright` or `.reversed`.
  var identifier: String {
    switch orientation {
    case .upright: "reference.detail.meaning.upright"
    case .reversed: "reference.detail.meaning.reversed"
    }
  }

  /// Whether there are keywords to show. A meaning without any shows no
  /// keyword line, not an empty one.
  var hasKeywords: Bool {
    !keywords.isEmpty
  }

  /// The keywords as one line of plain text. Glass chips replace it in #36.
  var keywordLine: String {
    keywords.joined(separator: " · ")
  }

  /// Both of `card`'s meanings, in the order detail shows them: the one for
  /// `leading`, the way the card lies, first, and the other second. Both are
  /// always there, whatever the reversals setting (FR-REF-3, ADR-0003).
  static func both(of card: ResolvedCard, leading: Orientation) -> [ReferenceMeaning] {
    [leading, leading.flipped].map { orientation in
      let meaning = card.meaning(orientation)
      return ReferenceMeaning(orientation: orientation, text: meaning.text, keywords: meaning.keywords)
    }
  }
}
