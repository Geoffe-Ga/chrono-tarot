// MARK: - RecordingClock

/// A clock that answers every sleep at once and records how long each one
/// asked for, so a test can prove the exact duration code waits, which an
/// immediate clock alone cannot (UX-1).
///
/// It stands still at ``TestInstant/zero``, so a sleep's deadline is its
/// duration. Like a real clock it throws when the sleeping task is cancelled,
/// and records nothing then.
public actor RecordingClock: Clock {
  // MARK: Lifecycle

  /// Creates the clock with nothing recorded.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  /// The duration of every sleep asked for, in order.
  public private(set) var sleeps: [Duration] = []

  public func sleep(until deadline: TestInstant, tolerance _: Duration?) throws {
    try Task.checkCancellation()
    sleeps.append(now.duration(to: deadline))
  }
}

/// The clock's time, which never moves, so it is read without the actor.
public extension RecordingClock {
  /// Always ``TestInstant/zero``.
  nonisolated var now: TestInstant {
    .zero
  }

  /// None: every sleep ends at once.
  nonisolated var minimumResolution: Duration {
    .zero
  }
}
