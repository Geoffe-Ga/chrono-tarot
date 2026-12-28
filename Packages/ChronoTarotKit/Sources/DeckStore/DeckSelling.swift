/// Sells decks: what one costs, buying it, and restoring what was bought
/// (FR-DECK-3, IAP-5, docs/adr/0035).
///
/// It is the part of a provider the Decks list is handed. It does not say
/// what the wearer owns, so the list cannot ask here and disagree with the
/// deck library.
public protocol DeckSelling: Sendable {
  /// What `product` costs, as the store writes it for this wearer, such as
  /// "2,99 €", or `nil` if that cannot be had now.
  func price(of product: DeckProduct) async -> String?

  /// Asks the wearer to buy `product`, and answers once they have decided.
  /// After ``PurchaseOutcome/bought`` the provider owns the deck.
  func buy(_ product: DeckProduct) async -> PurchaseOutcome

  /// Asks the App Store again for everything the wearer has bought, and says
  /// what that came to. The store may ask for their password, so it is called
  /// only when they ask for it.
  func restore() async -> RestoreOutcome
}
