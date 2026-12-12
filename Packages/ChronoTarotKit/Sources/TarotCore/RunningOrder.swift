/// The order a deck lists a group's cards in. Reference shows a group in it
/// and search breaks its ties by it, so the two cannot drift apart.
enum RunningOrder {
  /// `group`'s cards among `cards`, in the deck's running order. Cards with
  /// the same order keep position order, whatever order `cards` come in.
  static func cards(of group: CardGroup, in cards: [ResolvedCard]) -> [ResolvedCard] {
    cards
      .filter { $0.position.group == group }
      .sorted { ($0.order, $0.position.index) < ($1.order, $1.position.index) }
  }
}
