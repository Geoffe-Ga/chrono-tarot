import XCUIAutomation

extension XCUIApplication {
  /// Launch arguments that pin every setting off for one launch: reversals,
  /// quick reveal, and the retired swipe hint (QE-8).
  ///
  /// The app keeps its settings in the standard defaults, which outlive a
  /// run on the same simulator. `UserDefaults` reads `-<key> <value>`
  /// arguments ahead of anything stored, so a setting changed by hand or by
  /// an earlier run never leaks into a test, and the app needs no hook of
  /// its own. The keys are `Setting`'s raw values in ChronoTarotKit.
  static let settingsOff = ["-reversals", "NO", "-quickReveal", "NO", "-swipeHintRetired", "NO"]
}
