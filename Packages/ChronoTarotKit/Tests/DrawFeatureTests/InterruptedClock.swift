import TestSupport

/// A clock whose first waits are cancelled, as the view's task is when Draw
/// leaves the screen mid-wait, and whose later waits end at once and are
/// recorded. It stands still at the origin.
///
/// As a model's turn clock it lets a test drive the model into the card's
/// turn, `.revealing`, as the app does: the morph ends on the model's other
/// clock, the turn's wait is cancelled, and the card is left turning over
/// for the next wait to finish (re: #146).
actor InterruptedClock: Clock {
  // MARK: Lifecycle

  /// A clock that cancels its first `cancels` waits.
  init(cancels: Int = 1) {
    self.cancels = cancels
  }

  // MARK: Internal

  /// The duration of every wait that ran to its end, in order.
  private(set) var sleeps: [Duration] = []

  nonisolated var now: TestInstant {
    .zero
  }

  nonisolated var minimumResolution: Duration {
    .zero
  }

  func sleep(until deadline: TestInstant, tolerance _: Duration?) throws {
    try Task.checkCancellation()
    guard cancels == 0 else {
      cancels -= 1
      throw CancellationError()
    }

    sleeps.append(now.duration(to: deadline))
  }

  // MARK: Private

  /// How many more waits are cancelled.
  private var cancels: Int
}
