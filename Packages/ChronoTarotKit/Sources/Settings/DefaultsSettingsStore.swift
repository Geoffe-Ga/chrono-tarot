public import Foundation

/// Settings in `UserDefaults`, kept between launches (DATA-5).
///
/// It reads and writes the defaults it is given, and never chooses them:
/// only Live/ does, which passes the standard defaults until #37 moves the
/// settings into the App Group's suite with a one-time migration
/// (docs/adr/0020). That move changes only Live/ and the migration, not this
/// store. The `no_standard_defaults` lint rule keeps the standard defaults
/// out of every module but Live/ (#126). It is an actor so the defaults it
/// holds never cross an isolation boundary.
public actor DefaultsSettingsStore: SettingsStore {
  // MARK: Lifecycle

  /// A store over `defaults`, which it then holds alone: the caller passes
  /// the defaults in and keeps no use of them.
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

  // MARK: Private

  private let defaults: UserDefaults
}
