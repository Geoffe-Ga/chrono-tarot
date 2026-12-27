import Settings
@testable import DecksFeature

/// A store that records each write, and whether the model's toggles were
/// enabled at each read. It is isolated to the main actor, like the model,
/// so it can look at the model while a load is waiting on it.
@MainActor
final class ProbeSettingsStore: SettingsStore {
  // MARK: Lifecycle

  init(on: Set<Setting>) {
    self.on = on
  }

  // MARK: Internal

  /// One write: the setting and the value it was set to.
  struct Write: Equatable {
    let setting: Setting
    let isOn: Bool
  }

  /// The model to look at during each read.
  weak var model: SettingsModel?

  private(set) var writes: [Write] = []
  private(set) var enabledDuringReads: [Bool] = []

  func isOn(_ setting: Setting) -> Bool {
    if let model {
      enabledDuringReads.append(SettingsScreen(model: model).isEnabled)
    }
    return on.contains(setting)
  }

  func set(_ setting: Setting, to isOn: Bool) {
    writes.append(Write(setting: setting, isOn: isOn))
    if isOn {
      on.insert(setting)
    } else {
      on.remove(setting)
    }
  }

  // MARK: Private

  private var on: Set<Setting>
}
