#if DEBUG
import DeckLibrary

/// Launch arguments that only Debug builds read, so a UI test can reach a
/// state the bundled decks never produce on their own (QE-8).
///
/// The whole file is compiled out of Release. scripts/ci/archive_guard.py
/// fails a Release archive whose watch app contains the argument's text, so
/// a hook that leaks into Release is caught before it ships.
enum DebugLaunchHooks {
  /// Makes the deck source fail its first read and serve the bundled decks
  /// after that, so a UI test sees the deck-failure screen and a Retry that
  /// recovers (FR-DRAW-8). The archive guard searches for this exact text.
  static let failFirstDeckLoad = "-ChronoTarotUITestFailFirstDeckLoad"

  /// `source`, or `source` wrapped to fail its first read when the app was
  /// launched with `failFirstDeckLoad`.
  static func deckSource(_ source: any DeckSource, arguments: [String]) -> any DeckSource {
    arguments.contains(failFirstDeckLoad) ? FailFirstReadDeckSource(wrapping: source) : source
  }
}
#endif
