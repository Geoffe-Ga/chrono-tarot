import DeckStore

/// What the wearer is told of a restore (IAP-5).
extension RestoreOutcome {
  /// The line that says how it ended.
  var copy: SettingsCopy {
    switch self {
    case .restored: .restoreDone

    case .nothingFound: .restoreNothing

    case .offline: .restoreOffline

    case .unverified: .restoreUnverified

    case .cancelled,
         .failed: .restoreFailed
    }
  }

  /// Whether something went wrong, which is shown as a warning and plays the
  /// system's failure. Finding nothing, and a change of mind, are neither.
  var isProblem: Bool {
    switch self {
    case .failed,
         .offline,
         .unverified: true

    case .cancelled,
         .nothingFound,
         .restored: false
    }
  }
}
