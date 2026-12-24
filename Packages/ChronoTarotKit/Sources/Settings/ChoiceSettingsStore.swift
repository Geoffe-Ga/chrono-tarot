/// Where the wearer's single choices live, beside the switches of
/// ``SettingsStore`` and the lists of ``ListSettingsStore`` (DATA-5,
/// docs/adr/0030). DeckLibrary keeps the active deck through it.
public protocol ChoiceSettingsStore: Sendable {
  /// The value stored for `choice`, or `nil` when nothing is stored or what
  /// is stored is not a string.
  func value(of choice: SettingChoice) async -> String?

  /// Stores `value` for `choice`, from now on.
  func set(_ choice: SettingChoice, to value: String) async
}
