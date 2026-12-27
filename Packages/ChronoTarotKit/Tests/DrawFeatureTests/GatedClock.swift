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
    gate.isHeld
  }

  func sleep(until _: TestInstant, tolerance _: Duration?) async {
    sleeps += 1
    if sleeps == 1 {
      await gate.hold()
    }
  }

  /// Lets the first sleep end.
  func release() {
    gate.open()
  }

  // MARK: Private

  private let gate = Gate()
}
