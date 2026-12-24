import AppIntents
import Foundation
@testable import AppShell

/// An intent that draws through whatever the app registered, and returns the
/// answer as a value.
///
/// App Intents fills in a dependency only inside its own perform flow, and
/// lets a test start that flow only for an intent that returns a value, which
/// `DrawCardIntent` does not. This one looks up the same dependency, so it
/// proves the registration that `DrawCardIntent` relies on.
struct RegisteredDrawsIntent: AppIntent {
  // MARK: Lifecycle

  init() {
    self.init(manager: .shared)
  }

  init(manager: AppDependencyManager) {
    _draws = Dependency(manager: manager)
  }

  // MARK: Internal

  static let title = LocalizedStringResource("Draw through the registered draws")

  @Dependency var draws: IntentDraws

  func perform() async -> some IntentResult & ReturnsValue<String> {
    await .result(value: String(localized: draws.draw()))
  }
}
