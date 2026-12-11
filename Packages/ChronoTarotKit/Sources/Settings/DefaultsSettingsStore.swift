import Foundation

/// Settings in `UserDefaults`, kept between launches (DATA-5).
///
/// The app uses the standard defaults until the App Group exists; its
/// identifier waits on the bundle identifiers the owner has yet to confirm
/// (docs/SPEC.md 15, docs/adr/0020). It is an actor so the defaults it holds
/// never cross an isolation boundary.
public actor DefaultsSettingsStore: SettingsStore {
  // MARK: Lifecycle

  /// The store the app uses: the standard defaults.
  public init() {
    self.defaults = .standard
  }

  /// A store over the suite named `suiteName`, or `nil` if `UserDefaults`
  /// refuses the name. Tests use a suite of their own, never the app's.
  public init?(suiteName: String) {
    guard let suite = UserDefaults(suiteName: suiteName) else {
      return nil
    }

    self.defaults = suite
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
