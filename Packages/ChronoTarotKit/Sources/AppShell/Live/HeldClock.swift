#if DEBUG
import DesignSystem

/// The real clock, except that a wait longer than the orb's morph lasts a
/// day: the morph runs at its own length, and the card's turn then waits
/// until the wearer skips it. Debug builds use it when launched with
/// `DebugLaunchHooks.holdReveal`, so the UI test's skipping tap lands while
/// the card itself is turning over, however slow the simulator is. Release
/// builds never have it.
struct HeldClock: Clock {
  // MARK: Internal

  var now: ContinuousClock.Instant {
    clock.now
  }

  var minimumResolution: Duration {
    clock.minimumResolution
  }

  /// Whether a wait of `duration` is held: the card's turn is, and the
  /// morph, which is shorter, is not.
  static func holds(_ duration: Duration) -> Bool {
    duration > Motion.morph
  }

  func sleep(until deadline: ContinuousClock.Instant, tolerance: Duration?) async throws {
    if Self.holds(clock.now.duration(to: deadline)) {
      try await clock.sleep(for: Self.hold, tolerance: tolerance)
    } else {
      try await clock.sleep(until: deadline, tolerance: tolerance)
    }
  }

  // MARK: Private

  /// How long a held wait lasts.
  private static let hold = Duration.seconds(86400)

  private let clock = ContinuousClock()
}
#endif
