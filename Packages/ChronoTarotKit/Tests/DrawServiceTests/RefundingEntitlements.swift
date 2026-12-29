import DeckStore

/// A store whose wearer loses every deck they bought as soon as it has said
/// what they own, so a refund lands between that answer and all that follows
/// from it.
struct RefundingEntitlements: EntitlementProvider {
  /// What the wearer owns until then.
  let entitlements: FakeEntitlementProvider

  func ownedDecks(among products: [DeckProduct]) async -> DeckOwnership {
    let owned = await entitlements.ownedDecks(among: products)
    await entitlements.setOwned([])
    return owned
  }

  func changes() async -> AsyncStream<Void> {
    await entitlements.changes()
  }

  func listen() async {
    await entitlements.listen()
  }

  func price(of product: DeckProduct) async -> String? {
    await entitlements.price(of: product)
  }

  func buy(_ product: DeckProduct) async -> PurchaseOutcome {
    await entitlements.buy(product)
  }

  func restore() async -> RestoreOutcome {
    await entitlements.restore()
  }
}
