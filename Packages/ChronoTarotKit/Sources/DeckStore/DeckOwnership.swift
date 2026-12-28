/// What is known of the decks a wearer has bought (IAP-2, docs/adr/0037).
///
/// Not knowing is no answer about any deck. Whoever asks must not take it for
/// "has bought nothing", or a deck the wearer paid for would be locked, and
/// the free deck used in place of the one they chose.
public enum DeckOwnership: Hashable, Sendable {
  /// The wearer has bought exactly the decks with these identifiers.
  case known(Set<String>)

  /// Nothing has been learned yet: the first check was cut short.
  case unknown
}
