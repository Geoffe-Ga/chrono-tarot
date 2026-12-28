import os

/// The wearer's decks, as the App Store has them (IAP-2, IAP-6,
/// docs/adr/0037). Every Release build runs on it.
///
/// What a transaction does here:
///
/// - One whose signature does not hold unlocks nothing and is left
///   unfinished, so the store hands it over again at the next launch, when it
///   may hold.
/// - A verified purchase that is kept for good is recorded, told to every
///   listener, and then finished, whatever its product: a deck, a deck this
///   version does not have, or one taken back. Finishing it loses nothing,
///   because the store goes on listing it among the wearer's purchases.
/// - Any other verified purchase, such as a consumable, is left unfinished:
///   once finished, the store forgets it. The app sells none.
///
/// Nothing waits for a transaction to be finished, neither the wearer nor the
/// next transaction, since the store may never answer (#253). ``listen()``
/// finishes them, each beside the others. One not finished when the app goes
/// is handed over again at the next launch, and dealt with as if new.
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
  /// ``DeckOwnership/unknown`` if there is none. Only then are the listeners
  /// told to ask again: nothing would, and once one has, there is a whole
  /// answer and no more to tell. An answer that a purchase or a refund
  /// overtook is asked for again here.
  public func ownedDecks(among products: [DeckProduct]) async -> DeckOwnership {
    if await readBought() == .cutShort, !isBoughtKnown {
      tellListeners()
    }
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
    let (toFinish, finisher) = AsyncStream.makeStream(of: StoreTransaction.self)
    let turn = listensBegun
    listensBegun += 1
    finishers[turn] = finisher
    for transaction in unfinished {
      finisher.yield(transaction)
    }
    unfinished = []
    await withDiscardingTaskGroup { [storefront] group in
      group.addTask {
        await storefront.followUpdates { await self.settle($0) }
        finisher.finish()
      }
      for await transaction in toFinish {
        group.addTask { await transaction.finish() }
      }
    }
    finishers[turn] = nil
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
        settle(transaction)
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

  /// What is owned afterwards decides the outcome, not how the call ended,
  /// since a deck may arrive although the store says it failed. The listeners
  /// are told however it ends: the wearer may have closed Settings, which
  /// cancels this task, and then only they can ask what is owned.
  public func restore() async -> RestoreOutcome {
    let before = isBoughtKnown ? bought : nil
    var problem: RestoreOutcome?
    do {
      try await storefront.sync()
    } catch {
      Self.logger.error("Purchases were not restored: \(String(describing: error), privacy: .public)")
      problem = RestoreOutcome(error)
    }
    let read = await readBought()
    tellListeners()
    guard read != .cutShort else {
      return .failed
    }

    if let before, !bought.isSubset(of: before) {
      return .restored
    }
    if let problem {
      return problem
    }
    guard read == .whole else {
      return .unverified
    }

    return bought.isEmpty ? .nothingFound : .restored
  }

  // MARK: Internal

  /// Where each ``listen()`` still running takes the transactions to finish,
  /// by the turn it began in.
  private(set) var finishers: [Int: AsyncStream<StoreTransaction>.Continuation] = [:]

  // MARK: Private

  /// How a read of what is owned ended.
  private enum Read {
    /// It is all the store has, and every signature holds.
    case whole

    /// It is all the store has, and some of it could not be verified.
    case wholeWithUnverified

    /// The task was cancelled, so what the store said is not believed.
    case cutShort
  }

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

  /// How many times ``listen()`` has begun.
  private var listensBegun = 0

  /// The transactions to finish once something listens.
  private var unfinished: [StoreTransaction] = []

  /// Reads what is owned, again if a purchase or a refund overtook the read,
  /// and keeps it. A read cut short changes nothing.
  private func readBought() async -> Read {
    var asked: Int
    var listed: [StoreTransaction]
    repeat {
      asked = changesMade
      listed = await storefront.entitlements()
      guard !Task.isCancelled else {
        return .cutShort
      }
    } while asked != changesMade

    bought = Set(listed.filter(\.grantsDeck).map(\.productID))
    isBoughtKnown = true
    return listed.allSatisfy(\.isVerified) ? .whole : .wholeWithUnverified
  }

  /// Which of `products` are bought, as last known.
  private func ownership(among products: [DeckProduct]) -> DeckOwnership {
    guard isBoughtKnown else {
      return .unknown
    }

    return .known(Set(products.filter { bought.contains($0.productID) }.map(\.deckID)))
  }

  /// Applies the rules above to `transaction`.
  private func settle(_ transaction: StoreTransaction) {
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
    tellListeners()
    finish(transaction)
  }

  /// Has the latest ``listen()`` still running finish `transaction`, or the
  /// next one if none is. One that is ending takes no more.
  private func finish(_ transaction: StoreTransaction) {
    for (_, finisher) in finishers.sorted(by: { $0.key > $1.key }) {
      if case .enqueued = finisher.yield(transaction) {
        return
      }
    }
    unfinished.append(transaction)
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
