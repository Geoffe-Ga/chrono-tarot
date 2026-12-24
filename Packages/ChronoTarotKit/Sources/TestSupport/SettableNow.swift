public import Foundation
import Synchronization

/// The time as a test sets it, for code that asks for `now` again as the day
/// goes by (ARCH-6, QE-7). It never moves on its own.
public final class SettableNow: Sendable {
  // MARK: Lifecycle

  /// A time that starts at `date`.
  public init(_ date: Date) {
    self.held = Mutex(date)
  }

  // MARK: Public

  /// The time now. Pass it as `now`.
  @Sendable
  public func date() -> Date {
    held.withLock { $0 }
  }

  /// Moves the time to `date`, forwards or back.
  public func move(to date: Date) {
    held.withLock { $0 = date }
  }

  // MARK: Private

  private let held: Mutex<Date>
}
