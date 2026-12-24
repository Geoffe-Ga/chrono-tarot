import Foundation

/// The moments at which the wearer's local day may have become another one:
/// midnight, a new time zone, and a clock set to another time.
///
/// Apple documents that a new day is posted on wakeup if the watch was asleep,
/// with no promise of when it is received, and says nothing of an app that was
/// suspended. So the root view also asks when the app becomes active
/// (`CompositionRoot.activityChanged(isActive:)`).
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
