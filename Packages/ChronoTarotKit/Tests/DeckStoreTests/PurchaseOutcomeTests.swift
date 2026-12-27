import Foundation
import StoreKit
import Testing
@testable import DeckStore

/// What each error StoreKit throws in place of an answer means to the wearer
/// (IAP-6): only a missing connection has a line of its own.
struct PurchaseOutcomeTests {
  @Test(arguments: [
    (StoreKitError.networkError(URLError(.notConnectedToInternet)) as any Error, PurchaseOutcome.offline),
    (StoreKitError.userCancelled, .cancelled),
    (StoreKitError.unknown, .failed),
    (StoreKitError.notAvailableInStorefront, .failed),
    (Product.PurchaseError.productUnavailable, .failed),
    (Product.PurchaseError.purchaseNotAllowed, .failed),
    (CancellationError(), .failed),
  ])
  func `an error from the store is offline, a change of mind, or a failure`(
    error: any Error,
    outcome: PurchaseOutcome,
  ) {
    #expect(PurchaseOutcome(error) == outcome)
  }
}
