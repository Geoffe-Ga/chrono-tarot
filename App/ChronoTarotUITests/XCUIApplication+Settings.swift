import XCUIAutomation

extension XCUIApplication {
  /// Launch arguments that pin every setting off for one launch: reversals,
  /// quick reveal, and the retired swipe hint, and every list empty: the
  /// cards Reference last viewed (QE-8, docs/adr/0022).
  ///
  /// The app keeps its settings in the App Group's defaults, which outlive
  /// a run on the same simulator. `UserDefaults` reads `-<key> <value>`
  /// arguments ahead of anything stored, so a setting changed by hand or by
  /// an earlier run never leaks into a test, and the app needs no hook of
  /// its own. The keys are `Setting`'s raw values in ChronoTarotKit, which
  /// this target cannot import, and likewise `SettingList`'s, each pinned
  /// `()`, which `UserDefaults` reads as an empty array.
  /// `scripts/ci/settings_pins.py` fails the gate when they drift apart: a
  /// case left unpinned, a pin that names no case, or a pin that is not `NO`
  /// for a setting or `()` for a list (#124).
  static let settingsOff = [
    "-reversals", "NO", "-quickReveal", "NO", "-swipeHintRetired", "NO", "-recentCards", "()",
  ]
}
