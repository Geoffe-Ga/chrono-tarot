import DeckLibrary
import Foundation

/// The real world, read here and nowhere else (ARCH-6).
public extension CompositionRoot {
  /// The directories in the app bundle that hold deck packs, in the order the
  /// library reads them: the real packs first, so the first free one is the
  /// default deck, then the development pack, which only Debug builds bundle
  /// (docs/adr/0016). A directory the bundle lacks is left out.
  private static let deckDirectories = ["Decks", "DevelopmentDecks"]

  /// The composition root the app runs on: the operating system's secure
  /// generator (RNG-1), the deck packs in the app bundle, and the real clock.
  static func live() -> CompositionRoot {
    CompositionRoot(generator: SystemRandomNumberGenerator(), deckSource: liveDeckSource()) {
      Date.now
    }
  }

  /// The deck packs in the app bundle. A Debug build launched by a UI test
  /// may wrap them so the first read fails (QE-8); Release has no such hook.
  private static func liveDeckSource() -> any DeckSource {
    let roots = deckDirectories.compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }
    let bundled = BundleDeckSource(roots: roots)
    #if DEBUG
    return DebugLaunchHooks.deckSource(bundled, arguments: ProcessInfo.processInfo.arguments)
    #else
    return bundled
    #endif
  }
}
