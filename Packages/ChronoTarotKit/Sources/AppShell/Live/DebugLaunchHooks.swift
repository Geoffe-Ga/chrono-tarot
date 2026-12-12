#if DEBUG
import DeckLibrary
import Journal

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

  /// Lets the orb's morph run at its own length and makes the card's turn
  /// last a day, so the turn waits until it is skipped and a UI test's
  /// skipping tap lands while the card itself is turning over (UX-1). The
  /// archive guard searches for this exact text.
  static let holdReveal = "-ChronoTarotUITestHoldReveal"

  /// Keeps the journal in memory for the launch, so a UI test starts with an
  /// empty journal and counts only its own draws, whatever earlier runs
  /// saved on the simulator (QE-8). The archive guard searches for this
  /// exact text.
  static let inMemoryJournal = "-ChronoTarotUITestInMemoryJournal"

  /// A journal in memory when the app was launched with `inMemoryJournal`,
  /// or `nil`, and the app opens its journal on disk. If SwiftData cannot
  /// make one in memory, the journal is unavailable, as one on disk that
  /// cannot be opened would be.
  static func journal(arguments: [String]) -> (any JournalStore)? {
    guard arguments.contains(inMemoryJournal) else {
      return nil
    }

    do {
      return try SwiftDataJournalStore.inMemory()
    } catch {
      return UnavailableJournalStore()
    }
  }

  /// `source`, or `source` wrapped to fail its first read when the app was
  /// launched with `failFirstDeckLoad`.
  static func deckSource(_ source: any DeckSource, arguments: [String]) -> any DeckSource {
    arguments.contains(failFirstDeckLoad) ? FailFirstReadDeckSource(wrapping: source) : source
  }

  /// The clock the card's turn waits on: `clock`, or `clock` held, so every
  /// wait on it lasts a day, when the app was launched with `holdReveal`.
  static func turnClock(_ clock: ContinuousClock, arguments: [String]) -> any Clock<Duration> {
    arguments.contains(holdReveal) ? HeldClock(base: clock) : clock
  }
}
#endif
