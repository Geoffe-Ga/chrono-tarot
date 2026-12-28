public import DeckStore

/// An App Store a test scripts: what it sells, how each purchase ends, and
/// what arrives from outside. The provider's rules run over it, since
/// StoreKit answers nothing under `swift test` (docs/adr/0037).
///
/// Like StoreKit, it answers a cancelled task as if nothing had been bought,
/// lets a purchase go through in one, and follows updates until its task is
/// cancelled.
public actor ScriptedStorefront: DeckStorefront {
  // MARK: Lifecycle

  /// A store selling each product in `prices` at that price, whose wearer has
  /// bought `owned`.
  public init(owned: [String] = [], prices: [String: String] = [:]) {
    self.owned = owned
    self.prices = prices
  }

  // MARK: Public

  /// How a purchase from this store ends.
  public enum Ending: Sendable {
    /// It goes through, and the wearer owns the product.
    case bought

    /// The store says so, but its signature does not hold.
    case unverified

    /// It goes through for a product that is used up, such as a consumable.
    case usedUp

    /// It waits for approval.
    case pending

    /// The wearer cancels.
    case cancelled

    /// It cannot be made, for this reason.
    case failing(any Error)
  }

  /// Every product asked to be bought, in order.
  public private(set) var purchases: [String] = []

  /// Every product whose transaction was finished, in order.
  public private(set) var finished: [String] = []

  /// How many times this store has been asked what is owned.
  public private(set) var readCount = 0

  /// How many times this store was asked to fetch the purchases again.
  public private(set) var syncCount = 0

  /// Whether a sync is being held.
  public var isSyncHeld: Bool {
    syncGate.isHeld
  }

  /// Whether the finishing of a transaction is being held.
  public var isFinishHeld: Bool {
    finishGate.isHeld
  }

  /// Whether a purchase is being held.
  public var isPurchaseHeld: Bool {
    purchaseGate.isHeld
  }

  /// Whether a read of what is owned is being held.
  public var isReadHeld: Bool {
    readGate.isHeld
  }

  /// How many callers follow the updates now.
  public var followerCount: Int {
    followers.count
  }

  /// Ends the purchases from now on as `ending` says.
  public func endPurchases(_ ending: Ending) {
    self.ending = ending
  }

  /// Has every price fail with `error`.
  public func failPrices(_ error: any Error) {
    priceError = error
  }

  /// Has each sync from now on find `found`, bought before and not listed
  /// until then, and then fail with `error`, if there is one.
  public func endSyncs(finding found: [String] = [], failing error: (any Error)? = nil) {
    syncFinds = found
    syncError = error
  }

  /// Holds each sync from now on, even once its task is cancelled, as
  /// StoreKit's goes on. Make it through ``Call``.
  public func holdSyncs() {
    isHoldingSyncs = true
  }

  /// Lets the syncs held go, and holds no more.
  public func releaseSyncs() {
    isHoldingSyncs = false
    syncGate.release()
  }

  /// Holds each purchase from now on, even once its task is cancelled, as
  /// StoreKit's sheet stays up. Make it through ``Call``.
  public func holdPurchases() {
    isHoldingPurchases = true
  }

  /// Lets the purchases held go, and holds no more.
  public func releasePurchases() {
    isHoldingPurchases = false
    purchaseGate.release()
  }

  /// Holds the finishing of each transaction from now on, even once its task
  /// is cancelled, as if StoreKit never answered.
  public func holdFinishes() {
    isHoldingFinishes = true
  }

  /// Holds the finishing of no more transactions, and goes on holding those
  /// it holds.
  public func stopHoldingFinishes() {
    isHoldingFinishes = false
  }

  /// Lets the transactions held be finished, and holds no more.
  public func releaseFinishes() {
    isHoldingFinishes = false
    finishGate.release()
  }

  /// Holds each read of what is owned from now on. A held read answers with
  /// what was owned when it began.
  public func holdReads() {
    isHoldingReads = true
  }

  /// Lets the reads held go, and holds no more.
  public func releaseReads() {
    isHoldingReads = false
    readGate.release()
  }

  /// What `question` answers when its task is cancelled while this store is
  /// being asked what is owned.
  public func cutShort<Value: Sendable>(
    _ question: @escaping @Sendable () async throws -> Value,
  ) async throws -> Value {
    holdReads()
    defer { releaseReads() }
    let call = Call(question)
    try await waitUntil("the store is asked what is owned") { isReadHeld }
    call.cancel()
    return try await call.value("the question cut short is answered")
  }

  /// Hands everyone who follows a purchase of `productID` made elsewhere, or
  /// a refund of it if `isRevoked`, and changes what is owned to match.
  /// Returns once it has been dealt with.
  public func deliver(
    _ productID: String,
    isVerified: Bool = true,
    isNonConsumable: Bool = true,
    isRevoked: Bool = false,
  ) async {
    if isRevoked {
      owned.removeAll { $0 == productID }
    } else if isVerified, isNonConsumable {
      owned.append(productID)
    }
    let update = transaction(
      productID,
      isVerified: isVerified,
      isNonConsumable: isNonConsumable,
      isRevoked: isRevoked,
    )
    for handle in followers.values {
      await handle(update)
    }
  }

  /// Lists transactions a store may list among what is owned and that must
  /// count for nothing: one unverified, one taken back, one used up.
  public func listWorthless(_ productID: String) {
    worthless = [
      transaction(productID, isVerified: false),
      transaction(productID, isRevoked: true),
      transaction(productID, isNonConsumable: false),
    ]
  }

  public func price(ofProduct id: String) throws -> String? {
    if let priceError {
      throw priceError
    }
    return prices[id]
  }

  public func purchase(productID: String) async throws -> StorefrontAnswer {
    purchases.append(productID)
    if isHoldingPurchases {
      await purchaseGate.hold(pastCancellation: true)
    }
    switch ending {
    case .bought:
      owned.append(productID)
      return .bought(transaction(productID))

    case .unverified:
      return .bought(transaction(productID, isVerified: false))

    case .usedUp:
      return .bought(transaction(productID, isNonConsumable: false))

    case .pending:
      return .pending

    case .cancelled:
      return .cancelled

    case let .failing(error):
      throw error
    }
  }

  public func sync() async throws {
    syncCount += 1
    if isHoldingSyncs {
      await syncGate.hold(pastCancellation: true)
    }
    owned += syncFinds
    if let syncError {
      throw syncError
    }
  }

  public func entitlements() async -> [StoreTransaction] {
    readCount += 1
    let read = owned.map { transaction($0) } + worthless
    if isHoldingReads {
      await readGate.hold()
    }
    return Task.isCancelled ? [] : read
  }

  public func followUpdates(_ handle: @escaping @Sendable (StoreTransaction) async -> Void) async {
    let id = nextFollower
    nextFollower += 1
    followers[id] = handle
    await Gate().hold()
    followers[id] = nil
  }

  // MARK: Private

  private let purchaseGate = Gate()
  private let readGate = Gate()
  private let syncGate = Gate()
  private let finishGate = Gate()
  private let prices: [String: String]
  private var owned: [String]
  private var worthless: [StoreTransaction] = []
  private var ending = Ending.bought
  private var priceError: (any Error)?
  private var isHoldingPurchases = false
  private var isHoldingReads = false
  private var isHoldingSyncs = false
  private var syncFinds: [String] = []
  private var syncError: (any Error)?
  private var isHoldingFinishes = false
  private var followers: [Int: @Sendable (StoreTransaction) async -> Void] = [:]
  private var nextFollower = 0

  private func transaction(
    _ productID: String,
    isVerified: Bool = true,
    isNonConsumable: Bool = true,
    isRevoked: Bool = false,
  ) -> StoreTransaction {
    StoreTransaction(
      productID: productID,
      isVerified: isVerified,
      isNonConsumable: isNonConsumable,
      isRevoked: isRevoked,
      finish: { await self.noteFinished(productID) },
    )
  }

  private func noteFinished(_ productID: String) async {
    if isHoldingFinishes {
      await finishGate.hold(pastCancellation: true)
    }
    finished.append(productID)
  }
}
