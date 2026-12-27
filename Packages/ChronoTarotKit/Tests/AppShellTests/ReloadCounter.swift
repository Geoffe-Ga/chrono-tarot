import Synchronization

/// Counts the reloads asked for, from any task.
final class ReloadCounter: Sendable {
  // MARK: Internal

  var count: Int {
    held.withLock { $0 }
  }

  @Sendable
  func reload() {
    held.withLock { $0 += 1 }
  }

  // MARK: Private

  private let held = Mutex(0)
}
