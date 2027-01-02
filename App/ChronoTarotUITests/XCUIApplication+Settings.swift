import XCUIAutomation

extension XCUIApplication {
  /// Launch arguments that pin every setting off for one launch: reversals,
  /// quick reveal, and the retired scroll hint, every list empty: the cards
  /// Reference last viewed (QE-8, docs/adr/0022) and the lost decks the
  /// wearer was told of (docs/adr/0039), and every choice unset: the
  /// active deck, so the free deck is in use (docs/adr/0030).
  ///
  /// The app keeps its settings in the App Group's defaults, which outlive
  /// a run on the same simulator. `UserDefaults` reads `-<key> <value>`
  /// arguments ahead of anything stored, so a setting changed by hand or by
  /// an earlier run never leaks into a test, and the app needs no hook of
  /// its own. The keys are `Setting`'s raw values in ChronoTarotKit, which
  /// this target cannot import, and likewise `SettingList`'s, each pinned
  /// `()`, which `UserDefaults` reads as an empty array, and `SettingChoice`'s,
  /// for which an array is no string and so no choice.
  /// `scripts/ci/settings_pins.py` fails the gate when they drift apart: a
  /// case left unpinned, a pin that names no case, or a pin that is not `NO`
  /// for a setting or `()` for a list or a choice (#124).
  static let settingsOff = [
    "-reversals", "NO", "-quickReveal", "NO", "-scrollHintRetired", "NO", "-recentCards", "()",
    "-toldLostDecks", "()", "-activeDeck", "()",
  ]

  /// The launch argument that turns Reduce Motion on below the app's root
  /// for one launch, whatever the simulator's setting, so a UI test runs the
  /// cross-fades that stand in for the morph and the turns (QE-8, UX-2).
  /// Reduce Motion is the system's setting, not the app's, so no `-<key>`
  /// pin can reach it; Debug builds alone read this argument, and the
  /// archive guard fails a Release that holds its text. It is
  /// `DebugLaunchHooks.reduceMotion` in ChronoTarotKit, which this target
  /// cannot import.
  static let reduceMotion = ["-ChronoTarotUITestReduceMotion"]
}
