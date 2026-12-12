public import Foundation
public import TarotCore

/// What Reference's card detail shows (FR-REF-3): the art, the name, the
/// numeral when the deck gives one, the group's name, and both meanings with
/// their keywords, upright first.
public struct ReferenceCardDetail: Hashable, Sendable {
  /// Which card it is.
  public let position: CardPosition

  /// The name the card goes by: its title, else its numeral, else its position.
  public let name: String

  /// The numeral the deck prints on it, or `nil` if it prints none, as for
  /// the minor cards.
  public let numeral: String?

  /// The deck's name for the card's group.
  public let groupName: String

  /// The meanings, in the order they are shown: upright, then reversed.
  public let meanings: [ReferenceMeaning]

  /// The file of the card's full image, `cards/<position>.heic`.
  public let imageURL: URL

  /// The art's width over its height.
  public let aspectRatio: Double
}
