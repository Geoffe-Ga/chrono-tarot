@testable import DrawFeature

/// Records what the Draw model announces to VoiceOver, in order, in place of
/// posting it, so a test can check what the wearer would hear.
@MainActor
final class AnnouncementLog {
  /// Everything announced so far.
  private(set) var posted: [DrawAnnouncement] = []

  /// Records `announcement`. Pass it as the model's announcer.
  func record(_ announcement: DrawAnnouncement) {
    posted.append(announcement)
  }
}
