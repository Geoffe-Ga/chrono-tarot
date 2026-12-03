import AppShell
import SwiftUI

/// The entry point. Everything the app does lives in ChronoTarotKit; this type
/// builds the composition root once and hands the window to AppShell's root view.
@main
struct ChronoTarotApp: App {
  // MARK: Internal

  var body: some Scene {
    WindowGroup {
      RootView(root: root)
    }
  }

  // MARK: Private

  @State private var root = CompositionRoot.live()
}
