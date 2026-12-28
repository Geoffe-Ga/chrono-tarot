import Foundation
import StoreKit
import Testing
@testable import DeckStore

/// What each error StoreKit throws from a restore means to the wearer (IAP-5).
struct RestoreOutcomeTests {
  @Test(arguments: [
    (StoreKitError.networkError(URLError(.notConnectedToInternet)) as any Error, RestoreOutcome.offline),
    (StoreKitError.userCancelled, .cancelled),
    (StoreKitError.unknown, .failed),
    (CancellationError(), .failed),
  ])
  func `an error from the store is offline, a change of mind, or a failure`(
    error: any Error,
    outcome: RestoreOutcome,
  ) {
    #expect(RestoreOutcome(error) == outcome)
  }
}
