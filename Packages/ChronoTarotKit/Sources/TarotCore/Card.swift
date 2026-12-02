/// One card of a deck: its position and the title this deck gives it.
public struct Card: Hashable, Sendable {
  /// The position the card fills.
  public let id: CardID

  /// The deck's title for the card, such as "The Fool".
  public let title: String
}
