/// Settings held in memory, gone when the app quits. Tests use it (QE-7).
public actor InMemorySettingsStore: SettingsStore {
  // MARK: Lifecycle

  /// A store in which the settings in `on` are on and every other is off.
  public init(on: Set<Setting> = []) {
    self.on = on
  }

  // MARK: Public

  public func isOn(_ setting: Setting) -> Bool {
    on.contains(setting)
  }

  public func set(_ setting: Setting, to isOn: Bool) {
    if isOn {
      on.insert(setting)
    } else {
      on.remove(setting)
    }
  }

  // MARK: Private

  private var on: Set<Setting>
}
