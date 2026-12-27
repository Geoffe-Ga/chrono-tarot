public import DeckLibrary
import DeckStore
import Settings

public extension DeckLibrary {
  /// A library over `source` for a wearer who has chosen no deck and bought
  /// none, for the many tests that are not about either: the default deck is
  /// active.
  init(source: any DeckSource) {
    self.init(source: source, choices: InMemorySettingsStore(), entitlements: FreeDeckEntitlementProvider())
  }
}
