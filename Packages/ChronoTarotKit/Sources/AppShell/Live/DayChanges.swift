import Foundation

/// The moments at which the wearer's local day may have become another one:
/// midnight, a new time zone, and a clock set to another time.
///
/// The system posts each when it happens, or, for a watch that was asleep or
/// an app that was suspended, once it wakes.
enum DayChanges {
  /// The notifications the system posts at those moments.
  static let names: [Notification.Name] = [
    .NSCalendarDayChanged,
    .NSSystemTimeZoneDidChange,
    .NSSystemClockDidChange,
  ]

  /// Calls `changed` each time `center` posts one of ``names``, until the
  /// calling task is cancelled.
  static func follow(on center: NotificationCenter, _ changed: @escaping @Sendable () async -> Void) async {
    await withDiscardingTaskGroup { group in
      for name in names {
        group.addTask {
          for await _ in center.notifications(named: name) {
            await changed()
          }
        }
      }
    }
  }
}
