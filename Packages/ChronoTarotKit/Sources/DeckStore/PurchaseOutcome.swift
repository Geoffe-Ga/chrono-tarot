internal import StoreKit

/// How asking to buy a deck ended (IAP-6).
public enum PurchaseOutcome: Hashable, Sendable {
  /// The wearer bought it, and owns it now.
  case bought

  /// It waits for someone else's approval, such as a parent's. If they give
  /// it, the deck becomes owned later; if they do not, nothing says so.
  case pending

  /// The wearer changed their mind. That is no failure, and says nothing.
  case cancelled

  /// It could not be bought.
  case failed

  /// It could not be bought, since the App Store could not be reached.
  case offline

  /// The store says it was bought, but its signature does not hold, so it
  /// unlocks nothing.
  case unverified

  // MARK: Lifecycle

  /// What `error`, thrown by the store instead of an answer, means here.
  init(_ error: any Error) {
    switch error {
    case StoreKitError.networkError: self = .offline
    case StoreKitError.userCancelled: self = .cancelled
    default: self = .failed
    }
  }
}
