/// Answers one question: which deck identifiers does this wearer own?
/// (IAP-2, docs/adr/0030)
///
/// DeckLibrary asks it each time it lists the decks, makes one active or
/// finds the active one, so an answer is never kept here or there. The free
/// deck is the wearer's whatever a provider answers (IAP-7), so a provider
/// need not name it.
///
/// It cannot fail: a provider that cannot check answers with the best it
/// knows (IAP-3).
///
/// A provider also sells the decks (``DeckSelling``), since a purchase
/// changes its answer.
public protocol EntitlementProvider: DeckSelling {
  /// The identifiers of the decks this wearer has bought.
  func ownedDecks() async -> Set<String>

  /// A stream that yields each time ``ownedDecks()`` may answer differently,
  /// such as after a purchase or a refund. It carries no answer of its own:
  /// whoever hears it asks again, so there is one answer and not two.
  ///
  /// Each call makes a new stream, which hears the changes made after the
  /// call. One that ends says nothing will change again in this launch.
  func changes() async -> AsyncStream<Void>
}
