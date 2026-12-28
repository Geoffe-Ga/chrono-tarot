import DeckStore

/// A store that runs a step of the test's while it is being asked, before it
/// answers, so a test sees the model mid-question without waiting for it.
struct HookedDeckStore: DeckSelling {
  /// What answers, once the step has run.
  let store: FakeEntitlementProvider

  /// Runs while a price is asked for.
  var whilePricing: @MainActor @Sendable () -> Void = {
    // Nothing, unless the test says so.
  }

  /// Runs while a deck is being bought.
  var whileBuying: @MainActor @Sendable () async -> Void = {
    // Nothing, unless the test says so.
  }

  /// Runs while purchases are being restored.
  var whileRestoring: @MainActor @Sendable () async -> Void = {
    // Nothing, unless the test says so.
  }

  func price(of product: DeckProduct) async -> String? {
    await whilePricing()
    return await store.price(of: product)
  }

  func buy(_ product: DeckProduct) async -> PurchaseOutcome {
    await whileBuying()
    return await store.buy(product)
  }

  func restore() async -> RestoreOutcome {
    await whileRestoring()
    return await store.restore()
  }
}
