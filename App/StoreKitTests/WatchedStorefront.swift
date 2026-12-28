import DeckStore
@testable import AppShell

// MARK: - WatchedStorefront

/// The app's own ``StoreKitStorefront``, saying when it follows updates and
/// when a transaction has been finished. It changes no answer.
///
/// StoreKit reports neither, and an approval or a refund that comes before
/// the updates are followed is never delivered to this process. So a test
/// waits for the first before it causes one.
struct WatchedStorefront: DeckStorefront {
  // MARK: Lifecycle

  init() {
    (self.followings, self.following) = AsyncStream.makeStream()
    (self.finished, self.finishing) = AsyncStream.makeStream()
  }

  // MARK: Internal

  /// Each transaction, once StoreKit has finished it.
  let finished: AsyncStream<StoreTransaction>

  func price(ofProduct id: String) async throws -> String? {
    try await store.price(ofProduct: id)
  }

  func purchase(productID: String) async throws -> StorefrontAnswer {
    let answer = try await store.purchase(productID: productID)
    guard case let .bought(transaction) = answer else {
      return answer
    }

    return .bought(watched(transaction))
  }

  func sync() async throws {
    try await store.sync()
  }

  func entitlements() async -> [StoreTransaction] {
    await store.entitlements()
  }

  func followUpdates(_ handle: @escaping @Sendable (StoreTransaction) async -> Void) async {
    await store.followUpdates(begun: { following.yield() }, handle: { await handle(watched($0)) })
  }

  /// Returns once StoreKit's updates are followed, whatever comes after.
  func untilFollowing() async {
    _ = await followings.nextElement()
    await store.takeTurn()
  }

  // MARK: Private

  private let store = StoreKitStorefront()
  private let followings: AsyncStream<Void>
  private let following: AsyncStream<Void>.Continuation
  private let finishing: AsyncStream<StoreTransaction>.Continuation

  private func watched(_ transaction: StoreTransaction) -> StoreTransaction {
    StoreTransaction(
      productID: transaction.productID,
      isVerified: transaction.isVerified,
      isNonConsumable: transaction.isNonConsumable,
      isRevoked: transaction.isRevoked,
      finish: { [finishing] in
        await transaction.finish()
        finishing.yield(transaction)
      },
    )
  }
}

private extension StoreKitStorefront {
  /// `followUpdates`, saying first that it has begun. Both run on this actor,
  /// which lets nobody else in until something is waited for. The first wait
  /// is the read of the unfinished transactions, and the updates' iterator is
  /// made before it, so by then StoreKit listens.
  func followUpdates(begun: @Sendable () -> Void, handle: @Sendable (StoreTransaction) async -> Void) async {
    begun()
    await followUpdates(handle)
  }

  /// Returns once this actor is free.
  func takeTurn() {
    // Having run here is all a caller waits for.
  }
}
