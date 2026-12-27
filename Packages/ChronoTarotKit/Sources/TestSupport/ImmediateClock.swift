/// A clock whose every sleep returns at once, for tests that wait on the
/// injected clock (docs/SPEC.md 9.3: "a clock that advances instantly").
///
/// It never moves, and like a real clock it throws when the sleeping task is
/// cancelled, so a test of cancellation behaves as the app would.
public struct ImmediateClock: Clock {
  // MARK: Lifecycle

  /// Creates the clock.
  public init() {
    // It has no state.
  }

  // MARK: Public

  public var now: TestInstant {
    .zero
  }

  public var minimumResolution: Duration {
    .zero
  }

  public func sleep(until _: TestInstant, tolerance _: Duration?) throws {
    try Task.checkCancellation()
  }
}
