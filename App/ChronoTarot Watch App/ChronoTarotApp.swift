import AppIntents
import AppShell
import SwiftUI

/// The entry point. Everything the app does lives in ChronoTarotKit; this type
/// builds the composition root once, registers it for the App Intents, and hands
/// the window to AppShell's root view.
@main
struct ChronoTarotApp: App {
  // MARK: Lifecycle

  /// Builds and registers the root here, not in a scene: the system starts the
  /// app in the background to run an intent, and may never make a scene then
  /// (docs/adr/0029).
  init() {
    self.root = CompositionRoot.live()
    root.registerIntents(with: .shared)
  }

  // MARK: Internal

  var body: some Scene {
    WindowGroup {
      RootView(root: root)
        // Once Draw has read the deck, and again when another is active, so
        // Siri knows the active deck's cards by name (FR-SYS-3).
        .task(id: root.shortcutsKey) {
          root.refreshShortcuts(with: ChronoTarotShortcuts.updateAppShortcutParameters)
        }
    }
  }

  // MARK: Private

  private let root: CompositionRoot
}
