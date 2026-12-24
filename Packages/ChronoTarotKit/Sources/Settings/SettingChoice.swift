/// One of the single values the wearer chooses and the app keeps between
/// launches (DATA-5, docs/adr/0030). It sits beside ``Setting``, which holds
/// only switches, and ``SettingList``, which holds only lists. A choice is
/// unset until something is written to it.
///
/// The raw value is the choice's key in the defaults, and no raw value may be
/// a ``Setting``'s or a ``SettingList``'s too. A UI test pins a choice unset
/// for its launch by passing `-<key> ()` as launch arguments: `UserDefaults`
/// reads that as an empty array, which is not a string, ahead of anything
/// stored (QE-8). Every case must be pinned that way in
/// `XCUIApplication.settingsOff`; `scripts/ci/settings_pins.py` fails the gate
/// when a case is added or renamed without it.
public enum SettingChoice: String, CaseIterable, Sendable {
  /// The identifier of the deck the wearer chose to draw from, such as
  /// `waite-smith-1909` (FR-DECK-2). It is what they chose, not always what
  /// the app uses: DeckLibrary decides that, and may fall back to the free
  /// deck.
  case activeDeck
}
