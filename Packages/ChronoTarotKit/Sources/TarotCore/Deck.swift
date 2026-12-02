// MARK: - Deck

/// A deck: a name and its cards, in tarot order.
///
/// A deck always holds at least one card, because the only deck that exists
/// is `stub`. Deck packs, and the validation that keeps an empty one out,
/// arrive with the deck library (docs/SPEC.md 8.3 and 8.5).
public struct Deck: Hashable, Sendable {
  /// The deck's name.
  public let name: String

  /// The deck's cards, in tarot order.
  public let cards: [Card]
}

public extension Deck {
  /// A three-card stand-in for the real deck: the first three major arcana.
  ///
  /// It lets the draw run end to end before deck packs exist. The real deck
  /// and the draw engine replace it (#26).
  static let stub = Deck(
    name: "Stub deck",
    cards: [
      Card(id: CardID("major.00"), title: "The Fool"),
      Card(id: CardID("major.01"), title: "The Magician"),
      Card(id: CardID("major.02"), title: "The High Priestess"),
    ],
  )
}
