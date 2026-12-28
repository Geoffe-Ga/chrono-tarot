import DeckLibrary

/// What the app checks for a lost deck on: a change of either part runs
/// `CompositionRoot.checkForLostDeck()` again (ARCH-8, docs/adr/0039).
///
/// The first part runs it once Draw has read a deck. The second runs it when
/// the Decks list reads something new, as it does after a purchase, a refund,
/// a restore or a choice.
struct LostDeckCheck: Hashable {
  /// Whether Draw has read its deck, so the decks may be read again.
  let deckRead: Bool

  /// Every deck, as the Decks list last read them. Empty before that.
  let decks: [CatalogDeck]
}
