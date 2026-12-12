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
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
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
}
