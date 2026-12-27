import Accessibility

/// Something the Draw area tells a VoiceOver user as it happens, without
/// waiting for them to find it on screen (A11Y-1).
public enum DrawAnnouncement: Hashable, Sendable {
  /// A card was drawn, but it did not reach the journal (FR-DRAW-4).
  case notSaved

  /// The journal could not be read for the card of the day (FR-JRN-9).
  case dailyUnreadable

  /// A Retry of a deck that failed to load failed again (FR-DRAW-8).
  case retryFailed

  // MARK: Public

  /// Reads the announcement to VoiceOver. It does nothing when VoiceOver is off.
  @MainActor
  public func post() {
    AccessibilityNotification.Announcement(copy.string).post()
  }

  // MARK: Internal

  /// The line read out.
  var copy: DrawCopy {
    switch self {
    case .notSaved: .notSavedAnnouncement
    case .dailyUnreadable: .dailyUnreadable
    case .retryFailed: .retryFailedAnnouncement
    }
  }
}
