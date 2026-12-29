import Accessibility

/// What the note editor tells a VoiceOver user as it happens, without
/// waiting for them to find it on screen (A11Y-1, FR-JRN-9).
public enum JournalAnnouncement: Hashable, Sendable {
  /// The note could not be saved or deleted: the journal could not be
  /// written.
  case saveFailed

  /// The note could not be saved because its entry is gone from the
  /// journal.
  case entryGone

  // MARK: Public

  /// Reads the announcement to VoiceOver. It does nothing when VoiceOver is
  /// off.
  @MainActor
  public func post() {
    AccessibilityNotification.Announcement(copy.string).post()
  }

  // MARK: Internal

  /// The line read out, which the editor also shows.
  var copy: JournalCopy {
    switch self {
    case .saveFailed: .noteSaveFailed
    case .entryGone: .noteEntryGone
    }
  }
}
