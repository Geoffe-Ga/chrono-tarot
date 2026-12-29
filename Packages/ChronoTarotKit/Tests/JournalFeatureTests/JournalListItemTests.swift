import Journal
import Testing
@testable import JournalFeature

/// The rows of a day in the Journal, with the lines that say which entries
/// could not be deleted (re: #265).
@MainActor
struct JournalListItemTests {
  /// The line is a row of its own, which the list can scroll to.
  @Test
  func `a line follows the row of each entry that failed, and each has an identity of its own`() {
    let entries = JournalModels.entries(3)
    let failed = Set([entries[0].id])
    let items = JournalListItem.items(entries, failed: failed)
    #expect(items == [
      .entry(entries[0]),
      .failure(entries[0].id),
      .entry(entries[1]),
      .entry(entries[2]),
    ])
    #expect(Set(items.map(\.id)).count == items.count)
    #expect(JournalListItem.items(entries, failed: []).map(\.id) == entries.map { .entry($0.id) })
  }
}
