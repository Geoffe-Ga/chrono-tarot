import TarotCore
import Testing
@testable import Journal

/// The names the journal stores: a contract with every store already on a
/// wrist, so a rename of a Swift case never changes them.
struct JournalRecordTests {
  @Test
  func `orientations and kinds are stored under fixed names`() {
    #expect(Orientation.allCases.map(JournalRecord.name(of:)) == ["upright", "reversed"])
    #expect(JournalEntry.Kind.allCases.map(JournalRecord.name(of:)) == ["ordinary", "daily"])
  }

  @Test
  func `a row stores the card by its position identifier`() {
    let row = JournalRecord.row(for: Entries.entry(1, position: CardPosition.allCases[17]))
    #expect(row.cardID == CardPosition.allCases[17].rawValue)
  }
}
