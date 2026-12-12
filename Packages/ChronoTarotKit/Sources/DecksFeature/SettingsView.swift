import DesignSystem
public import SwiftUI

/// Settings (FR-SET-1): the reversals and quick reveal toggles, both off on
/// a first launch. Draw presents it as a sheet from its gear; Restore
/// Purchases (#47), About (#60) and the decks (#43) join it later.
///
/// Every word comes from DecksFeature's String Catalog through
/// `SettingsCopy` (NFR-7, docs/adr/0019).
public struct SettingsView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: SettingsModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    List {
      Section {
        Toggle(isOn: $model.reversals) { SettingsCopy.reversals.text.font(Typography.body) }
          .accessibilityHint(SettingsCopy.reversalsHint.text)
          .accessibilityIdentifier("settings.reversals")
        Toggle(isOn: $model.quickReveal) { SettingsCopy.quickReveal.text.font(Typography.body) }
          .accessibilityHint(SettingsCopy.quickRevealHint.text)
          .accessibilityIdentifier("settings.quickReveal")
      } header: {
        SettingsCopy.title
          .text
          .font(Typography.heading)
          .accessibilityAddTraits(.isHeader)
      }
    }
    .disabled(!SettingsScreen(model: model).isEnabled)
    .accessibilityIdentifier("settings")
    // Loads what the store holds each time the screen appears, and writes
    // each change back as it is made, both in the view's tasks (ARCH-8).
    .task { await model.load() }
    .task(id: SettingsScreen(model: model)) { await model.save() }
  }

  // MARK: Private

  @Bindable private var model: SettingsModel
}
