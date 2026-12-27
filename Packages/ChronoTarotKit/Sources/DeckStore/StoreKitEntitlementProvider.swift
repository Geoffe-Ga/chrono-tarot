import os

/// The wearer's decks, as the App Store has them (IAP-2, IAP-6,
/// docs/adr/0037). Every Release build runs on it.
///
/// What a transaction does here:
///
/// - One whose signature does not hold unlocks nothing and is left
///   unfinished, so the store hands it over again at the next launch, when it
///   may hold.
/// - A verified purchase that is kept for good is recorded, finished, and
///   told to every listener, whatever its product: a deck, a deck this
///   version does not have, or one taken back. Finishing it loses nothing,
///   because the store goes on listing it among the wearer's purchases.
/// - Any other verified purchase, such as a consumable, is left unfinished:
///   once finished, the store forgets it. The app sells none.
public actor StoreKitEntitlementProvider: EntitlementProvider {
  // MARK: Lifecycle

  /// A provider over `storefront`. Nothing is asked of it yet.
  public init(storefront: any DeckStorefront) {
    self.storefront = storefront
  }

  // MARK: Public

  /// Asks the store each time, so its answer is never an old one.
  ///
  /// StoreKit answers a cancelled task as if nothing had been bought. So an
  /// answer read in one is not believed: the last whole one stands, or
  /// ``DeckOwnership/unknown`` if there is none, and the listeners are told
  /// to ask again. An answer that a purchase or a refund overtook is asked
  /// for again here.
  public func ownedDecks(among products: [DeckProduct]) async -> DeckOwnership {
    var asked: Int
    var found: Set<String>
    repeat {
      asked = changesMade
      found = await Set(storefront.entitlements().filter(\.grantsDeck).map(\.productID))
      guard !Task.isCancelled else {
        tellListeners()
        return ownership(among: products)
      }
    } while asked != changesMade

    bought = found
    isBoughtKnown = true
    return ownership(among: products)
  }

  /// A stream of what this provider learns from now on. If something was to
  /// be told while nobody listened, the first listener hears it at once.
  public func changes() -> AsyncStream<Void> {
    let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
    listeners.append(continuation)
    if isTellingOwed {
      tellListeners()
    }
    return stream
  }

  public func listen() async {
    await storefront.followUpdates { transaction in
      await self.settle(transaction)
    }
  }

  public func price(of product: DeckProduct) async -> String? {
    do {
      return try await storefront.price(ofProduct: product.productID)
    } catch {
      Self.logger.error("A price could not be had: \(String(describing: error), privacy: .public)")
      return nil
    }
  }

  public func buy(_ product: DeckProduct) async -> PurchaseOutcome {
    do {
      switch try await storefront.purchase(productID: product.productID) {
      case let .bought(transaction):
        await settle(transaction)
        guard transaction.isVerified else {
          return .unverified
        }

        return transaction.grantsDeck ? .bought : .failed

      case .pending:
        return .pending

      case .cancelled:
        return .cancelled
      }
    } catch {
      Self.logger.error("A deck was not bought: \(String(describing: error), privacy: .public)")
      return PurchaseOutcome(error)
    }
  }

  // MARK: Private

  private static let logger = Logger(subsystem: "com.creekmasons.ChronoTarot", category: "DeckStore")

  private let storefront: any DeckStorefront

  /// The products bought, as last known.
  private var bought: Set<String> = []

  /// Whether the store has given a whole answer yet. Until it has, ``bought``
  /// holds no more than what was bought since launch.
  private var isBoughtKnown = false

  /// How many transactions have changed ``bought``, so a read under way can
  /// tell that one overtook it.
  private var changesMade = 0

  /// Whether there was something to tell while nobody listened.
  private var isTellingOwed = false

  private var listeners: [AsyncStream<Void>.Continuation] = []

  /// Which of `products` are bought, as last known.
  private func ownership(among products: [DeckProduct]) -> DeckOwnership {
    guard isBoughtKnown else {
      return .unknown
    }

    return .known(Set(products.filter { bought.contains($0.productID) }.map(\.deckID)))
  }

  /// Applies the rules above to `transaction`.
  private func settle(_ transaction: StoreTransaction) async {
    guard transaction.isVerified, transaction.isNonConsumable else {
      Self.logger.error("Left unfinished, and unlocked nothing: \(transaction.productID, privacy: .public)")
      return
    }

    if transaction.isRevoked {
      bought.remove(transaction.productID)
    } else {
      bought.insert(transaction.productID)
    }
    changesMade += 1
    await transaction.finish()
    tellListeners()
  }

  /// Tells every listener to ask again, and forgets those that have gone.
  private func tellListeners() {
    listeners.removeAll { listener in
      if case .terminated = listener.yield() {
        return true
      }
      return false
    }
    isTellingOwed = listeners.isEmpty
  }
}
