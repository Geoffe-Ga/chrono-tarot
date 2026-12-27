import AppIntents
import Foundation
import Widgets

/// An intent that presses the draw control through whatever the app
/// registered, and returns a value, for the reason ``RegisteredDrawsIntent``
/// gives: it proves the registration `DrawControlIntent` relies on.
struct RegisteredControlIntent: AppIntent {
  // MARK: Lifecycle

  init() {
    self.init(manager: .shared)
  }

  init(manager: AppDependencyManager) {
    _requests = Dependency(manager: manager)
  }

  // MARK: Internal

  static let title = LocalizedStringResource("Press the registered draw control")

  @Dependency var requests: DrawControlRequests

  @MainActor
  func perform() -> some IntentResult & ReturnsValue<Bool> {
    requests.request()
    return .result(value: true)
  }
}
