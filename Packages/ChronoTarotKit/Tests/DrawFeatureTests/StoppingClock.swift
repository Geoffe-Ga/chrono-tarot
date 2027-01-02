import TestSupport

/// A clock whose first waits end at once, and whose next is cancelled, as the
/// view's task is, so a test can run a loop that waits for ever a given number
/// of times round. It can hold the first until the test releases it, so a test
/// can act meanwhile. It records every wait asked for, and stands still at the
/// origin.
actor StoppingClock: Clock {
  // MARK: Lifecycle

  /// A clock that ends its first `count` waits, the first of them only once it
  /// is released if `holdsFirst`.
  init(after count: Int, holdsFirst: Bool = false) {
    self.left = count
    self.holdsFirst = holdsFirst
  }

  // MARK: Internal

  /// The duration of every wait asked for, in order.
  private(set) var waits: [Duration] = []

  /// Whether the first wait is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  nonisolated var now: TestInstant {
    .zero
  }

  nonisolated var minimumResolution: Duration {
    .zero
  }

  func sleep(until deadline: TestInstant, tolerance _: Duration?) async throws {
    waits.append(now.duration(to: deadline))
    guard left > 0 else {
      throw CancellationError()
    }

    left -= 1
    if holdsFirst, waits.count == 1 {
      await gate.hold()
    }
  }

  /// Lets a held first wait end.
  func release() {
    gate.open()
  }

  // MARK: Private

  private let holdsFirst: Bool
  private let gate = Gate()

  /// How many more waits end.
  private var left: Int
}
