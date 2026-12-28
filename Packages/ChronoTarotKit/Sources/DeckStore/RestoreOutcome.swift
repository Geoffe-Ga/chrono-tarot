internal import StoreKit

/// How asking to restore purchases ended (IAP-5).
public enum RestoreOutcome: Hashable, Sendable {
  /// The wearer owns what they bought: a deck came back, or none was missing.
  case restored

  /// The App Store has no purchase of theirs.
  case nothingFound

  /// The wearer closed the App Store's prompt, or StoreKit says so: what is
  /// owned is as it was.
  case cancelled

  /// Purchases could not be restored, or what is owned could not be learned.
  case failed

  /// The App Store could not be reached.
  case offline

  /// The App Store lists a purchase whose signature does not hold, so it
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
