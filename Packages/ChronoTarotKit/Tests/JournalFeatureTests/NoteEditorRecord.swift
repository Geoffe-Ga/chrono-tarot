import Journal
@testable import JournalFeature

/// What a note editor under test reported: each entry it saved and each
/// announcement it posted, in order.
@MainActor
final class NoteEditorRecord {
  /// The entries the editor handed to `onSaved`.
  private(set) var saved: [JournalEntry] = []

  /// The announcements the editor posted.
  private(set) var posted: [JournalAnnouncement] = []

  /// Records an entry the editor saved.
  func record(_ entry: JournalEntry) {
    saved.append(entry)
  }

  /// Records an announcement the editor posted.
  func record(_ announcement: JournalAnnouncement) {
    posted.append(announcement)
  }
}
