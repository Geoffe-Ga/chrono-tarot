import AppShell
import SwiftUI

/// The entry point. Everything the app does lives in ChronoTarotKit; this type
/// only hands the window to AppShell's root view.
@main
struct ChronoTarotApp: App {
  // MARK: Internal

  var body: some Scene {
    WindowGroup {
      RootView(model: model)
    }
  }

  // MARK: Private

  @State private var model = RootModel()
}
