import DeckStore
import Settings

/// Settings whose wearer loses every deck they bought while one of them is
/// being read, so a refund lands at a known point inside a draw. The read
/// ends once the refund has.
struct RefundingSettings: SettingsStore, ChoiceSettingsStore {
  /// Where in a draw the refund lands.
  enum Moment: CaseIterable {
    /// As the library reads which deck was chosen, once it has asked what is
    /// owned.
    case choiceRead

    /// As the draw reads whether reversals are on, once it has its deck.
    case reversalsRead
  }

  /// The settings read.
  let settings: InMemorySettingsStore

  /// What the wearer owns until then.
  let entitlements: FakeEntitlementProvider

  /// When the refund lands.
  let moment: Moment

  func isOn(_ setting: Setting) async -> Bool {
    if moment == .reversalsRead {
      await entitlements.setOwned([])
    }
    return await settings.isOn(setting)
  }

  func set(_ setting: Setting, to isOn: Bool) async {
    await settings.set(setting, to: isOn)
  }

  func value(of choice: SettingChoice) async -> String? {
    if moment == .choiceRead {
      await entitlements.setOwned([])
    }
    return await settings.value(of: choice)
  }

  func set(_ choice: SettingChoice, to value: String) async {
    await settings.set(choice, to: value)
  }
}
