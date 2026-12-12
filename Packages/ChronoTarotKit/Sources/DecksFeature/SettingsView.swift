import DesignSystem
import Settings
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
        Toggle(isOn: toggle(.reversals)) { SettingsCopy.reversals.text.font(Typography.body) }
          .accessibilityHint(SettingsCopy.reversalsHint.text)
          .accessibilityIdentifier("settings.reversals")
        Toggle(isOn: toggle(.quickReveal)) { SettingsCopy.quickReveal.text.font(Typography.body) }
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
    // each change the wearer makes back as it is made, both in the view's
    // tasks (ARCH-8). The save task also runs as the screen appears and
    // after each load, and then writes nothing: nothing has changed (#125).
    .task { await model.load() }
    .task(id: SettingsScreen(model: model)) { await model.save() }
  }

  // MARK: Internal

  /// The toggle for `setting`: it shows the model's value, and a flip goes
  /// through `SettingsModel.change(_:to:)`, so the model knows to save it.
  func toggle(_ setting: Setting) -> Binding<Bool> {
    Binding { [model] in
      model.isOn(setting)
    } set: { [model] isOn in
      model.change(setting, to: isOn)
    }
  }

  // MARK: Private

  private let model: SettingsModel
}
