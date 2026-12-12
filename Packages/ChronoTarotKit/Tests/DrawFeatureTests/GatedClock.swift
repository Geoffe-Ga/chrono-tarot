import TestSupport

/// A clock that holds its first sleep until the test releases it, so a test
/// can act while the model is waiting out the morph, as the wearer's tap
/// does. Later sleeps end at once. It stands still at the origin.
actor GatedClock: Clock {
  // MARK: Internal

  /// How many sleeps were asked for.
  private(set) var sleeps = 0

  nonisolated var now: TestInstant {
    .zero
  }

  nonisolated var minimumResolution: Duration {
    .zero
  }

  /// Whether the first sleep is being held.
  var isHeld: Bool {
    gate != nil
  }

  func sleep(until _: TestInstant, tolerance _: Duration?) async {
    sleeps += 1
    if sleeps == 1, !released {
      await withCheckedContinuation { gate = $0 }
    }
  }

  /// Lets the first sleep end.
  func release() {
    released = true
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private var released = false
  private var gate: CheckedContinuation<Void, Never>?
}
