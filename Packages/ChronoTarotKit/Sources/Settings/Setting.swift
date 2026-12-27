/// One of the small values the app keeps between launches (DATA-5,
/// docs/adr/0020). Each is off until it is turned on, so a first launch has
/// reversals and quick reveal off (FR-SET-1).
///
/// The raw value is the setting's key in the defaults. A UI test pins a
/// setting for its launch by passing `-<key> NO` as launch arguments, which
/// `UserDefaults` reads ahead of anything stored (QE-8). Every case must be
/// pinned off in `XCUIApplication.settingsOff`; `scripts/ci/settings_pins.py`
/// fails the gate when a case is added or renamed without it (#124).
public enum Setting: String, CaseIterable, Sendable {
  /// Whether a draw may come up reversed (FR-DRAW-3, ADR-0003).
  case reversals

  /// Whether a drawn card shows at once, with no turn (UX-1).
  case quickReveal

  /// Whether the wearer has put a revealed card away, which retires the hint
  /// that says how to draw again (owner ruling on #29, 2026-12-09). It is
  /// remembered, not shown in Settings.
  case swipeHintRetired
}
