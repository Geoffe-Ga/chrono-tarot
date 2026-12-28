import XCUIAutomation

extension XCUIApplication {
  /// The launch argument that keeps the journal in memory for one launch,
  /// so a UI test starts from an empty journal and counts only its own
  /// draws, whatever earlier runs saved on the simulator (QE-8). Debug
  /// builds alone read it, and the archive guard fails a Release that holds
  /// its text. It is `DebugLaunchHooks.inMemoryJournal` in ChronoTarotKit,
  /// which this target cannot import.
  static let inMemoryJournal = ["-ChronoTarotUITestInMemoryJournal"]

  /// The launch argument that keeps the journal in memory, as
  /// ``inMemoryJournal`` does, and opens it already holding The Fool from
  /// the Development Deck, drawn upright and then, a minute later, reversed,
  /// so a UI test sees a reversed entry without seeding the draw (QE-8).
  /// Debug builds alone read it, and the archive guard fails a Release that
  /// holds its text. It is `DebugLaunchHooks.reversedJournalEntry` in
  /// ChronoTarotKit, and the entries are its `reversedJournalFixtures`.
  static let reversedJournalEntry = ["-ChronoTarotUITestReversedJournalEntry"]

  /// ``settingsOff`` with `keys` turned on instead: every other setting stays
  /// pinned off and every list empty, so only `keys` differ from a pinned
  /// launch (QE-8).
  static func settingsOff(turningOn keys: String...) -> [String] {
    unpinned(keys) + keys.flatMap { ["-\($0)", "YES"] }
  }

  /// ``settingsOff`` with a pin taken out for each of `keys`: the key and the
  /// value after it. The setting then reads what the App Group's defaults
  /// hold.
  static func settingsOff(except keys: String...) -> [String] {
    unpinned(keys)
  }

  /// ``settingsOff`` with no pin for any of `keys`.
  private static func unpinned(_ keys: [String]) -> [String] {
    var arguments = settingsOff
    for key in keys {
      if let index = arguments.firstIndex(of: "-\(key)") {
        arguments.removeSubrange(index ... index + 1)
      }
    }
    return arguments
  }
}
