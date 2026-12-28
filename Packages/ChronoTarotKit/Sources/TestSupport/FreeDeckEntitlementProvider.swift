public import DeckStore

/// The entitlements of a wearer who has bought nothing, which never change:
/// they own the free deck alone (IAP-7).
///
/// It is for the many tests that are not about buying. It holds nothing and
/// takes nothing, so nothing can make it answer with a deck.
public struct FreeDeckEntitlementProvider: EntitlementProvider {
  // MARK: Lifecycle

  /// The provider. There is nothing to give it.
  public init() {
    // It has no state.
  }

  // MARK: Public

  /// No bought deck.
  public func ownedDecks(among _: [DeckProduct]) -> DeckOwnership {
    .known([])
  }

  /// Returns at once: nothing arrives.
  public func listen() {
    // There is no store.
  }

  /// A stream that has already ended: nothing will change.
  public func changes() -> AsyncStream<Void> {
    AsyncStream { $0.finish() }
  }

  /// No price: nothing is for sale.
  public func price(of _: DeckProduct) -> String? {
    nil
  }

  /// Nothing is for sale, so nothing is bought.
  public func buy(_: DeckProduct) -> PurchaseOutcome {
    .failed
  }

  /// Nothing was bought, so nothing is found.
  public func restore() -> RestoreOutcome {
    .nothingFound
  }
}
