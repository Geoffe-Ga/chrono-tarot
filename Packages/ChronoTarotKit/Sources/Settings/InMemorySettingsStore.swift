/// Settings held in memory, gone when the app quits. Tests use it (QE-7).
public actor InMemorySettingsStore: SettingsStore, ListSettingsStore, ChoiceSettingsStore {
  // MARK: Lifecycle

  /// A store in which the settings in `on` are on and every other is off,
  /// each list holds what `lists` gives it, or nothing, and each choice is
  /// what `choices` gives it, or unset.
  public init(
    on: Set<Setting> = [],
    lists: [SettingList: [String]] = [:],
    choices: [SettingChoice: String] = [:],
  ) {
    self.on = on
    self.lists = lists
    self.choices = choices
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

  public func list(_ list: SettingList) -> [String] {
    lists[list, default: []]
  }

  public func set(_ list: SettingList, to values: [String]) {
    lists[list] = values
  }

  public func value(of choice: SettingChoice) -> String? {
    choices[choice]
  }

  public func set(_ choice: SettingChoice, to value: String) {
    choices[choice] = value
  }

  // MARK: Private

  private var on: Set<Setting>
  private var lists: [SettingList: [String]]
  private var choices: [SettingChoice: String]
}
