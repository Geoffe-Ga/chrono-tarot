import DeckLibrary
import Foundation
import Settings

/// The real world, read here and nowhere else (ARCH-6).
public extension CompositionRoot {
  /// The directories in the app bundle that hold deck packs, in the order the
  /// library reads them: the real packs first, so the first free one is the
  /// default deck, then the development pack, which only Debug builds bundle
  /// (docs/adr/0016). A directory the bundle lacks is left out.
  private static let deckDirectories = ["Decks", "DevelopmentDecks"]

  /// The composition root the app runs on: the operating system's secure
  /// generator (RNG-1), the deck packs in the app bundle, the settings and
  /// Reference's recently viewed cards in the standard defaults, a new random
  /// id for each journal entry (docs/SPEC.md 8.6), and the real clocks.
  ///
  /// The defaults are chosen here and nowhere else (#126): the settings
  /// store is handed the standard defaults, and the `no_standard_defaults`
  /// lint rule keeps every other module from naming them. The settings move
  /// to the App Group's defaults (DATA-5) with #37, which changes only this
  /// line and adds a one-time migration of each setting and list from the standard
  /// defaults (docs/adr/0020). A UI test pins each setting off for its
  /// launch with `-<key> NO` arguments, and each list empty with `-<key> ()`,
  /// which the defaults read first (QE-8, docs/adr/0022).
  static func live() -> CompositionRoot {
    CompositionRoot(
      generator: SystemRandomNumberGenerator(),
      deckSource: liveDeckSource(),
      settings: DefaultsSettingsStore(defaults: .standard),
      clock: ContinuousClock(),
      turnClock: turnClock(),
      makeID: { UUID() },
      now: { Date.now },
    )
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

  /// The clock the card's turn waits on. A Debug build launched by a UI
  /// test may hold the turn until it is skipped (QE-8); Release has no such
  /// hook.
  private static func turnClock() -> any Clock<Duration> {
    #if DEBUG
    DebugLaunchHooks.turnClock(ContinuousClock(), arguments: ProcessInfo.processInfo.arguments)
    #else
    ContinuousClock()
    #endif
  }
}
