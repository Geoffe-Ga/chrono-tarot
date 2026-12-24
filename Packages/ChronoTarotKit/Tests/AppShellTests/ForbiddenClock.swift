import Testing
import TestSupport

/// A clock that fails the test if anything sleeps on it, for proving that a
/// path never waits (FR-SYS-1).
struct ForbiddenClock: Clock {
  var now: TestInstant {
    .zero
  }

  var minimumResolution: Duration {
    .zero
  }

  func sleep(until deadline: TestInstant, tolerance _: Duration?) {
    Issue.record("the clock was asked to sleep until \(deadline.offset)")
  }
}
