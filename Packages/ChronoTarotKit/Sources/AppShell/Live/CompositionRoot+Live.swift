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
  /// generator (RNG-1), the deck packs in the app bundle, and the real clocks.
  static func live() -> CompositionRoot {
    let roots = deckDirectories.compactMap { Bundle.main.url(forResource: $0, withExtension: nil) }
    return CompositionRoot(
      generator: SystemRandomNumberGenerator(),
      deckSource: BundleDeckSource(roots: roots),
      clock: revealClock(),
    ) {
      Date.now
    }
  }

  /// The clock the reveal waits on: the real one, or, in a Debug build
  /// launched with `-holdReveal` by the UI test, one that holds the reveal
  /// until it is skipped.
  private static func revealClock() -> any Clock<Duration> {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("-holdReveal") {
      return HeldClock()
    }
    #endif
    return ContinuousClock()
  }
}
