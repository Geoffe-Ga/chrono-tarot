#if DEBUG
/// Entitlements a test, or a Debug build, decides: the wearer owns exactly
/// the decks it is given, until ``setOwned(_:)`` or a purchase changes them
/// (IAP-11). It charges nothing: a purchase ends as it is told to.
///
/// The whole file is compiled out of Release, so Release code that named it
/// would not build, and scripts/ci/archive_guard.py fails a Release archive
/// whose watch app holds this type's name (docs/adr/0030). Nothing a wearer
/// can do in a shipped app reaches it.
public actor FakeEntitlementProvider: EntitlementProvider {
  // MARK: Lifecycle

  /// A provider whose wearer owns `owned`, which sells each deck in `prices`
  /// at that price, whose purchases end as `outcome` says, and who gets
  /// `restorable` back by restoring, which ends as `restoreOutcome` says.
  public init(
    owned: Set<String> = [],
    prices: [String: String] = [:],
    outcome: PurchaseOutcome = .bought,
    restorable: Set<String> = [],
    restoreOutcome: RestoreOutcome? = nil,
  ) {
    self.owned = owned
    self.prices = prices
    self.outcome = outcome
    self.restorable = restorable
    self.restoreOutcome = restoreOutcome
  }

  // MARK: Public

  /// Every product asked to be bought, in order.
  public private(set) var purchases: [DeckProduct] = []

  /// How many times the wearer's purchases were asked for again.
  public private(set) var restoreCount = 0

  /// How many streams ``changes()`` has made, so a test can wait until the
  /// app listens before it changes anything.
  public var listenerCount: Int {
    listeners.count
  }

  /// The decks owned, whatever is for sale: a test need not name a product
  /// to own a deck.
  public func ownedDecks(among _: [DeckProduct]) -> DeckOwnership {
    .known(owned)
  }

  /// Returns at once: only ``setOwned(_:)`` and a purchase change anything.
  public func listen() {
    // Nothing arrives.
  }

  /// A stream of the changes ``setOwned(_:)`` makes from now on. Changes
  /// nobody has heard yet are heard as one.
  public func changes() -> AsyncStream<Void> {
    let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    listeners.append(continuation)
    return stream
  }

  /// Changes the decks the wearer owns to `decks`, as a purchase, a restore
  /// or a refund would, and tells every listener.
  public func setOwned(_ decks: Set<String>) {
    owned = decks
    for listener in listeners {
      listener.yield()
    }
  }

  /// The price the deck was given, or `nil` if it was given none.
  public func price(of product: DeckProduct) -> String? {
    prices[product.deckID]
  }

  /// Ends as the provider was told purchases end. Once bought, the deck is
  /// owned, and every listener is told.
  public func buy(_ product: DeckProduct) -> PurchaseOutcome {
    purchases.append(product)
    if outcome == .bought {
      setOwned(owned.union([product.deckID]))
    }
    return outcome
  }

  /// Gives back what it was told restoring finds, tells every listener, and
  /// ends as it was told to, or else as the App Store would: with nothing
  /// found if nothing is owned.
  public func restore() -> RestoreOutcome {
    restoreCount += 1
    setOwned(owned.union(restorable))
    return restoreOutcome ?? (owned.isEmpty ? .nothingFound : .restored)
  }

  /// Ends every stream, as a provider with nothing more to say would.
  public func finish() {
    for listener in listeners {
      listener.finish()
    }
    listeners = []
  }

  // MARK: Private

  private let prices: [String: String]
  private let outcome: PurchaseOutcome
  private let restorable: Set<String>
  private let restoreOutcome: RestoreOutcome?
  private var owned: Set<String>
  private var listeners: [AsyncStream<Void>.Continuation] = []
}
#endif
