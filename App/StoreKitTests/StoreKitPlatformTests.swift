import Foundation
import StoreKit
import StoreKitTest
import Testing

/// What StoreKit itself does on watchOS, in the cases the app's purchases rely
/// on (docs/SPEC.md IAP-10, docs/adr/0036). No ChronoTarot code runs here: a
/// failure means that the platform, or the test harness, has changed.
///
/// Serialized, because every test uses the simulator's one test store. The
/// time limit ends a wait for an update that never arrives, because
/// `Transaction.updates` ends when its task is cancelled (#228).
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)))
struct StoreKitPlatformTests {
  @Test
  func `a purchase succeeds, verified, and is owned before and after it is finished`() async throws {
    let store = try TestStore()

    let result = try await store.deck().purchase()

    guard case let .success(verification) = result else {
      Issue.record("the purchase answered \(result)")
      return
    }

    let transaction = try verification.payloadValue
    #expect(transaction.productID == TestStore.deckID)
    #expect(try await store.owned() == [TestStore.deckID])
    await transaction.finish()
    #expect(try await store.owned() == [TestStore.deckID])
  }

  @Test
  func `a pending purchase owns nothing until it is approved, and then arrives as an update`() async throws {
    let store = try TestStore()
    store.session.askToBuyEnabled = true

    let result = try await store.deck().purchase()

    guard case .pending = result else {
      Issue.record("the purchase answered \(result)")
      return
    }

    #expect(try await store.owned().isEmpty)
    let waiting = try #require(store.session.allTransactions().first)
    #expect(waiting.pendingAskToBuyConfirmation)

    // Listening starts when the iterator is made, and an approval that comes
    // before it is never delivered to this process. So it is made first.
    var updates = Transaction.updates.makeAsyncIterator()
    try store.session.approveAskToBuyTransaction(identifier: waiting.identifier)

    let transaction = try #require(await updates.next(), "an approval arrives as an update").payloadValue
    #expect(transaction.productID == TestStore.deckID)
    await transaction.finish()
    #expect(try await store.owned() == [TestStore.deckID])
  }

  @Test
  func `a purchase the store refuses throws its reason and owns nothing`() async throws {
    let store = try TestStore()
    let deck = try await store.deck()
    try await store.session.setSimulatedError(.purchase(.productUnavailable), forAPI: .purchase)

    let error = await #expect(throws: Product.PurchaseError.self) {
      try await deck.purchase()
    }

    guard case .productUnavailable = error else {
      Issue.record("the purchase threw \(String(describing: error))")
      return
    }

    #expect(try await store.owned().isEmpty)
  }

  @Test
  func `a purchase with no connection throws a network error and owns nothing`() async throws {
    let store = try TestStore()
    let deck = try await store.deck()
    let offline = URLError(.notConnectedToInternet)
    try await store.session.setSimulatedError(.generic(.networkError(offline)), forAPI: .purchase)

    let error = await #expect(throws: StoreKitError.self) {
      try await deck.purchase()
    }

    guard case let .networkError(reason) = error else {
      Issue.record("the purchase threw \(String(describing: error))")
      return
    }

    #expect(reason.code == .notConnectedToInternet)
    #expect(try await store.owned().isEmpty)
  }

  /// What keeps a purchase in one test, or one run, out of the next.
  @Test
  func `opening the test store again clears what an earlier run bought`() async throws {
    let earlier = try TestStore()
    _ = try await earlier.deck().purchase()
    #expect(try await earlier.owned() == [TestStore.deckID])

    let store = try TestStore()

    #expect(try await store.owned().isEmpty)
    #expect(store.session.allTransactions().isEmpty)
  }
}
