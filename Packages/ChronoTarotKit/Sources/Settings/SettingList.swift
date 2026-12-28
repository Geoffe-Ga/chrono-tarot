/// One of the lists the app keeps between launches (DATA-5,
/// docs/adr/0022). It sits beside ``Setting``, which holds only switches,
/// rather than inside it. Each list is empty until something is written to it.
///
/// The raw value is the list's key in the defaults, and no raw value may be
/// a ``Setting``'s too. A UI test pins a list empty for its launch by passing
/// `-<key> ()` as launch arguments, which `UserDefaults` reads ahead of
/// anything stored (QE-8). Every case must be pinned that way in
/// `XCUIApplication.settingsOff`; `scripts/ci/settings_pins.py` fails the gate
/// when a case is added or renamed without it.
public enum SettingList: String, CaseIterable, Sendable {
  /// The cards last viewed in Reference, most recent first, as card position
  /// identifiers such as `major.13` (FR-REF-6). Never a journal entry.
  case recentCards

  /// The decks whose loss the wearer has been told of, as deck identifiers
  /// (IAP-4, docs/adr/0039). A deck is taken out once it is owned again, so
  /// a second loss is told too.
  case toldLostDecks
}
