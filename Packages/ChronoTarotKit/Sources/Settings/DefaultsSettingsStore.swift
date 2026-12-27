public import Foundation

/// Settings in `UserDefaults`, kept between launches (DATA-5): the switches
/// of ``SettingsStore``, the lists of ``ListSettingsStore`` (docs/adr/0022)
/// and the choices of ``ChoiceSettingsStore`` (docs/adr/0030), each under its
/// raw value as its key.
///
/// It reads and writes the defaults it is given, and never chooses them:
/// only Live/ does, which passes the App Group's suite after
/// ``SettingsMigration`` has copied the settings there from the standard
/// defaults (docs/adr/0020, docs/adr/0024). The `no_standard_defaults` lint
/// rule keeps the standard defaults
/// out of every module but Live/ (#126). It is an actor so the defaults it
/// holds never cross an isolation boundary.
public actor DefaultsSettingsStore: SettingsStore, ListSettingsStore, ChoiceSettingsStore {
  // MARK: Lifecycle

  /// A store over `defaults`. The parameter is `sending`, so the caller
  /// keeps no use of this reference. That does not make the defaults the
  /// store's alone: `.standard`, which Live/ passes, is one process-wide
  /// object, and instances over one suite share what they hold. Sharing
  /// them is safe because `UserDefaults` is thread-safe (#142).
  public init(defaults: sending UserDefaults) {
    self.defaults = defaults
  }

  /// A store over the suite named `suiteName`, or `nil` if `UserDefaults`
  /// refuses the name. Tests use a suite of their own, never the app's.
  public init?(suiteName: String) {
    guard let suite = UserDefaults(suiteName: suiteName) else {
      return nil
    }

    self.init(defaults: suite)
  }

  // MARK: Public

  public func isOn(_ setting: Setting) -> Bool {
    defaults.bool(forKey: setting.rawValue)
  }

  public func set(_ setting: Setting, to isOn: Bool) {
    defaults.set(isOn, forKey: setting.rawValue)
  }

  public func list(_ list: SettingList) -> [String] {
    defaults.stringArray(forKey: list.rawValue) ?? []
  }

  public func set(_ list: SettingList, to values: [String]) {
    defaults.set(values, forKey: list.rawValue)
  }

  public func value(of choice: SettingChoice) -> String? {
    defaults.string(forKey: choice.rawValue)
  }

  public func set(_ choice: SettingChoice, to value: String) {
    defaults.set(value, forKey: choice.rawValue)
  }

  // MARK: Private

  private let defaults: UserDefaults
}
