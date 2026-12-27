public import Foundation
public import TarotCore

/// A card search found (FR-REF-5): its name and its group's name beside its
/// thumbnail. Results span groups, so each one names its group. A result is
/// only ever given the thumbnail, never the full image (NFR-3).
public struct ReferenceSearchResult: Hashable, Sendable, Identifiable {
  // MARK: Public

  /// Which card it is.
  public let position: CardPosition

  /// The name the card goes by.
  public let name: String

  /// The name VoiceOver reads: the title, or, for a card the deck prints
  /// untitled, its position's name rather than the numeral it shows
  /// (docs/SPEC.md 8.5).
  public let spokenName: String

  /// The deck's name for the card's group.
  public let groupName: String

  /// The file of the card's thumbnail, `thumbs/<position>.heic`.
  public let thumbnailURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double

  public var id: CardPosition {
    position
  }

  // MARK: Internal

  /// The row's identifier for UI tests: `reference.search.result.<position>`.
  var identifier: String {
    "reference.search.result.\(position.rawValue)"
  }

  /// What VoiceOver reads for the row: the spoken name, then the group.
  var accessibilityLabel: String {
    accessibilityLabel(format: ReferenceCopy.searchResultLabel.string)
  }

  /// The row's label laid out by `format`, whose two placeholders take the
  /// spoken name and then the group's name.
  func accessibilityLabel(format: String) -> String {
    String(format: format, spokenName, groupName)
  }
}
