import Settings

/// A store whose reads and writes can be held until the test lets each one
/// return, so a test can overlap two loads, or a change and a save, in an
/// exact order with no sleeps (#142).
///
/// A held read returns the value the store held when the read was asked
/// for, as a slow read of the real defaults would. A write that returns into
/// a cancelled task is dropped, as a store that honours cancellation would
/// drop it. It is isolated to the main actor, like the model, so the test
/// and the model take turns on one actor.
///
/// It lives in a file of its own: a second declaration in a `@Test` suite's
/// file crashes SourceKit in `swiftlint analyze` (docs/linting.md).
@MainActor
final class HeldSettingsStore: SettingsStore {
  // MARK: Lifecycle

  init(on: Set<Setting>) {
    self.stored = on
  }

  // MARK: Internal

  /// Whether a read waits until the test releases it.
  var holdsReads = false

  /// Whether a write waits until the test releases it.
  var holdsWrites = false

  /// The settings that are on now.
  private(set) var stored: Set<Setting>

  func isOn(_ setting: Setting) async -> Bool {
    let value = stored.contains(setting)
    guard holdsReads else {
      return value
    }

    await hold()
    return value
  }

  func set(_ setting: Setting, to isOn: Bool) async {
    if holdsWrites {
      await hold()
    }
    guard !Task.isCancelled else {
      return
    }

    if isOn {
      stored.insert(setting)
    } else {
      stored.remove(setting)
    }
  }

  /// Returns once `count` calls are held, which is how a test knows a load
  /// or a save has reached the store.
  func untilHolding(_ count: Int) async {
    while held.count < count {
      await withCheckedContinuation { waiter = $0 }
    }
  }

  /// Lets the call that has been held longest return.
  func releaseOldest() {
    held.removeFirst().resume()
  }

  // MARK: Private

  /// The held calls, oldest first.
  private var held: [CheckedContinuation<Void, Never>] = []

  /// The test, waiting in `untilHolding(_:)` for another call to be held.
  private var waiter: CheckedContinuation<Void, Never>?

  private func hold() async {
    await withCheckedContinuation { continuation in
      held.append(continuation)
      waiter?.resume()
      waiter = nil
    }
  }
}
