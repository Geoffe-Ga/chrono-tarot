import Accessibility
import DeckStore

/// How a restore ended, told to a VoiceOver user as it ends, without waiting
/// for them to find the line that says so (A11Y-1).
public struct RestoreAnnouncement: Hashable, Sendable {
  // MARK: Lifecycle

  /// The announcement of a restore that ended as `outcome`.
  init(_ outcome: RestoreOutcome) {
    self.outcome = outcome
  }

  // MARK: Public

  /// Reads the announcement to VoiceOver. It does nothing when VoiceOver is
  /// off.
  @MainActor
  public func post() {
    AccessibilityNotification.Announcement(outcome.copy.string).post()
  }

  // MARK: Internal

  let outcome: RestoreOutcome
}
