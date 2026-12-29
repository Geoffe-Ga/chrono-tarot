import DeckStore
import Settings

/// Settings whose wearer loses every deck they bought as the draw reads
/// whether reversals are on, once it has its deck, so a refund lands at a
/// known point inside a draw. The read ends once the refund has.
struct RefundingSettings: SettingsStore {
  /// The settings read.
  let settings: InMemorySettingsStore

  /// What the wearer owns until then.
  let entitlements: FakeEntitlementProvider

  func isOn(_ setting: Setting) async -> Bool {
    await entitlements.setOwned([])
    return await settings.isOn(setting)
  }

  func set(_ setting: Setting, to isOn: Bool) async {
    await settings.set(setting, to: isOn)
  }
}
