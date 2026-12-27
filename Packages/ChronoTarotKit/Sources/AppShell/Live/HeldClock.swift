#if DEBUG
/// The clock the card's turn waits on in a Debug build launched with
/// `DebugLaunchHooks.holdReveal`: it tells the time by the clock it wraps,
/// and every wait on it lasts a day, so the turn waits until the wearer
/// skips it and the UI test's skipping tap lands while the card itself is
/// turning over, however slow the simulator is. The morph waits on the
/// model's `clock`, not this one, and runs at its own length. Release
/// builds never have it.
///
/// It holds every wait, however short, because the model, not the clock,
/// says which wait is the turn: the turn alone waits on this clock (#134).
struct HeldClock<Base: Clock>: Clock where Base.Duration == Duration {
  // MARK: Lifecycle

  /// A clock that holds every wait on `base`.
  init(base: Base) {
    self.base = base
  }

  // MARK: Internal

  /// How long a held wait lasts.
  static var hold: Duration {
    .seconds(86400)
  }

  var now: Base.Instant {
    base.now
  }

  var minimumResolution: Duration {
    base.minimumResolution
  }

  func sleep(until _: Base.Instant, tolerance: Duration?) async throws {
    try await base.sleep(for: Self.hold, tolerance: tolerance)
  }

  // MARK: Private

  private let base: Base
}
#endif
