import XCUIAutomation

extension XCUIApplication {
  /// The launch argument that keeps the journal in memory for one launch,
  /// so a UI test starts from an empty journal and counts only its own
  /// draws, whatever earlier runs saved on the simulator (QE-8). Debug
  /// builds alone read it, and the archive guard fails a Release that holds
  /// its text. It is `DebugLaunchHooks.inMemoryJournal` in ChronoTarotKit,
  /// which this target cannot import.
  static let inMemoryJournal = ["-ChronoTarotUITestInMemoryJournal"]

  /// ``settingsOff`` with one pin taken out: `key` and the value after it.
  /// The setting then reads what the App Group's defaults hold.
  static func settingsOff(except key: String) -> [String] {
    var arguments = settingsOff
    if let index = arguments.firstIndex(of: "-\(key)") {
      arguments.removeSubrange(index ... index + 1)
    }
    return arguments
  }
}
