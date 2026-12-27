import DeckStore

/// Why the last purchase on a deck's page did not go through, which the page
/// says above its Buy button (IAP-6). A purchase the wearer cancelled is no
/// problem, and one that waits for approval is not over.
public enum PurchaseProblem: Hashable, Sendable {
  /// It could not be made.
  case failed

  /// The App Store could not be reached.
  case offline

  /// The App Store's signature on it does not hold.
  case unverified

  // MARK: Lifecycle

  /// The problem with a purchase that ended as `outcome`, or `nil` if there
  /// is none.
  init?(_ outcome: PurchaseOutcome) {
    switch outcome {
    case .failed: self = .failed

    case .offline: self = .offline

    case .unverified: self = .unverified

    case .bought,
         .cancelled,
         .pending: return nil
    }
  }

  // MARK: Internal

  /// The line that says so.
  var copy: SettingsCopy {
    switch self {
    case .failed: .buyFailed
    case .offline: .buyOffline
    case .unverified: .buyUnverified
    }
  }
}
