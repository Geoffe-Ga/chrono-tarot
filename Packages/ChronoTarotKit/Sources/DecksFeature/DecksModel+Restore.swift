import DeckStore

/// Restoring purchases (IAP-5), from Settings and from the page of a deck the
/// wearer does not own. Both show the one restore, since there is one App
/// Store account to ask.
///
/// It runs only when the wearer taps the button: the App Store may ask for
/// their password.
public extension DecksModel {
  /// Whether purchases can be asked for now: one thing is asked of the App
  /// Store at a time.
  var canRestore: Bool {
    !isRestoring && buying == nil
  }

  /// The wearer taps Restore Purchases. The view answers it with
  /// ``completeRestore()``.
  func requestRestore() {
    guard canRestore else {
      return
    }

    restoreOutcome = nil
    lastProblem = nil
    isRestoring = true
    restoresAsked += 1
  }

  /// Has the store restore the wearer's purchases, if they asked, and then
  /// reads the list again, so what shows as owned is the library's answer.
  ///
  /// Closing Settings cancels this task but not what the store is doing. How
  /// it ends is then neither shown nor played, and the list is not read here:
  /// a cancelled task is given an old answer, which could replace the one
  /// AppShell reads when the provider tells it to (docs/adr/0037).
  func completeRestore() async {
    guard isRestoring, !isRunningRestore else {
      return
    }

    isRunningRestore = true
    let outcome = await store.restore()
    if !Task.isCancelled {
      await load()
    }
    isRunningRestore = false
    isRestoring = false
    guard !Task.isCancelled else {
      return
    }

    restoreOutcome = outcome
    noteEnding(outcome.copy)
    if outcome == .restored {
      restoresMade += 1
    }
    if outcome.isProblem {
      restoreFailures += 1
    }
    announceRestore(RestoreAnnouncement(outcome))
  }
}
