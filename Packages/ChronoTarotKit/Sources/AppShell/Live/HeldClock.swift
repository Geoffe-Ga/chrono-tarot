#if DEBUG
/// The real clock, except that every sleep lasts a day: the reveal then waits
/// until the wearer skips it. Debug builds use it when launched with
/// `DebugLaunchHooks.holdReveal`, so the UI test's skipping tap lands while the card is still
/// turning over however slow the simulator is. Release builds never have it.
struct HeldClock: Clock {
  // MARK: Internal

  var now: ContinuousClock.Instant {
    clock.now
  }

  var minimumResolution: Duration {
    clock.minimumResolution
  }

  func sleep(until _: ContinuousClock.Instant, tolerance: Duration?) async throws {
    try await clock.sleep(for: Self.hold, tolerance: tolerance)
  }

  // MARK: Private

  /// How long each sleep lasts.
  private static let hold = Duration.seconds(86400)

  private let clock = ContinuousClock()
}
#endif
