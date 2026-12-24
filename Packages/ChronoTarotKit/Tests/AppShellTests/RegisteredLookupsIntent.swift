import AppIntents
import Foundation
@testable import AppShell

/// An intent that looks up one card through whatever the app registered, and
/// returns the answer as a value, for the reason ``RegisteredDrawsIntent``
/// gives: it proves the registration `LookUpCardIntent` and `CardQuery` rely
/// on.
struct RegisteredLookupsIntent: AppIntent {
  // MARK: Lifecycle

  init() {
    self.init(manager: .shared)
  }

  init(manager: AppDependencyManager) {
    _lookups = Dependency(manager: manager)
  }

  // MARK: Internal

  static let title = LocalizedStringResource("Look up through the registered lookups")

  @Dependency var lookups: IntentLookups

  func perform() async -> some IntentResult & ReturnsValue<String> {
    await .result(value: String(localized: lookups.meaning(ofCard: "major.08")))
  }
}
