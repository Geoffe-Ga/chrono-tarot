import Accessibility

/// What the Journal and its note editor tell a VoiceOver user as it happens,
/// without waiting for them to find it on screen (A11Y-1, FR-JRN-9).
public enum JournalAnnouncement: Hashable, Sendable {
  /// The note could not be saved or deleted: the journal could not be
  /// written.
  case saveFailed

  /// The note could not be saved because its entry is gone from the
  /// journal.
  case entryGone

  /// Entries could not be deleted.
  case deleteFailed

  /// The entries could not be counted before Delete All.
  case countFailed

  /// The entries could not be read for Select All.
  case selectAllFailed

  // MARK: Public

  /// Reads the announcement to VoiceOver. It does nothing when VoiceOver is
  /// off.
  @MainActor
  public func post() {
    AccessibilityNotification.Announcement(copy.string).post()
  }

  // MARK: Internal

  /// The line read out, which the screen also shows.
  var copy: JournalCopy {
    switch self {
    case .saveFailed: .noteSaveFailed
    case .entryGone: .noteEntryGone
    case .deleteFailed: .deleteFailed
    case .countFailed: .countFailed
    case .selectAllFailed: .selectAllFailed
    }
  }
}
