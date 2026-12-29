/// Answers one question: which deck identifiers does this wearer own?
/// (IAP-2, docs/adr/0030)
///
/// DeckLibrary asks it each time it lists the decks, makes a sold one active
/// or finds a sold one active, so an answer is never kept here or there. The
/// free deck is the wearer's whatever a provider answers (IAP-7), so a
/// provider need not name it.
///
/// It cannot fail: a provider that cannot check answers with the best it
/// knows (IAP-3), and says so if it knows nothing yet
/// (``DeckOwnership/unknown``, docs/adr/0037).
///
/// A provider also sells the decks (``DeckSelling``), since a purchase
/// changes its answer.
public protocol EntitlementProvider: DeckSelling {
  /// Which of the decks sold as `products` this wearer has bought. The store
  /// knows products and the deck library knows which deck each one unlocks,
  /// so the library says what it sells.
  func ownedDecks(among products: [DeckProduct]) async -> DeckOwnership

  /// A stream that yields each time ``ownedDecks(among:)`` may answer differently,
  /// such as after a purchase or a refund. It carries no answer of its own:
  /// whoever hears it asks again, so there is one answer and not two.
  ///
  /// Each call makes a new stream, which hears the changes made after the
  /// call. One that ends says nothing will change again in this launch.
  func changes() async -> AsyncStream<Void>

  /// Takes what arrives from the store on its own, such as an approval, a
  /// purchase on another device or a refund, and tells every ``changes()``
  /// stream. It runs until its task is cancelled, or returns at once if
  /// nothing can arrive. The app runs it for as long as it is open.
  func listen() async
}
