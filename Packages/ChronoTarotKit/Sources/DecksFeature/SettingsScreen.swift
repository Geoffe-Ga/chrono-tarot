/// What the Settings screen shows for the model's state. `SettingsView` takes
/// it from here, so a test of this mapping checks the screen without
/// rendering it, and the view's save task is keyed on it.
struct SettingsScreen: Equatable {
  // MARK: Lifecycle

  /// What the screen shows for `model` as it stands.
  @MainActor
  init(model: SettingsModel) {
    self.init(reversals: model.reversals, quickReveal: model.quickReveal, isEnabled: model.isLoaded)
  }

  /// A screen with these toggles, enabled or not.
  init(reversals: Bool, quickReveal: Bool, isEnabled: Bool) {
    self.reversals = reversals
    self.quickReveal = quickReveal
    self.isEnabled = isEnabled
  }

  // MARK: Internal

  /// Whether the reversals toggle is on.
  let reversals: Bool

  /// Whether the quick reveal toggle is on.
  let quickReveal: Bool

  /// Whether the toggles can be changed: once the store has loaded.
  let isEnabled: Bool
}
