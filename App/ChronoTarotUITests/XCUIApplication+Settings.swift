import XCUIAutomation

extension XCUIApplication {
  /// Launch arguments that pin every setting off for one launch: reversals,
  /// quick reveal, and the retired swipe hint (QE-8).
  ///
  /// The app keeps its settings in the standard defaults, which outlive a
  /// run on the same simulator. `UserDefaults` reads `-<key> <value>`
  /// arguments ahead of anything stored, so a setting changed by hand or by
  /// an earlier run never leaks into a test, and the app needs no hook of
  /// its own. The keys are `Setting`'s raw values in ChronoTarotKit, which
  /// this target cannot import, so `scripts/ci/settings_pins.py` fails the
  /// gate when the two drift apart: a case left unpinned, a pin that names
  /// no case, or a pin that is not `NO` (#124).
  static let settingsOff = ["-reversals", "NO", "-quickReveal", "NO", "-swipeHintRetired", "NO"]
}
