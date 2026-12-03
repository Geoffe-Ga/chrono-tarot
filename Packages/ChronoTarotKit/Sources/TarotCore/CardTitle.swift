/// A resolved card's title, or the deck's explicit choice to print none.
///
/// The Marseille deck prints no title on Death. The card is untitled on
/// purpose, which is not the same as a title left empty by mistake: the
/// interface shows the number and the art, and VoiceOver reads the position's
/// name (docs/SPEC.md 8.5).
public enum CardTitle: Hashable, Sendable {
  /// The card carries this title.
  case titled(String)

  /// The deck prints no title on this card.
  case untitled
}
