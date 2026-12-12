#if DEBUG
import DeckLibrary
import DesignSystem
import Journal
import Testing
import TestSupport
@testable import AppShell

/// The Debug-only launch hook a UI test uses to make the deck fail (QE-8).
/// Release compiles the hook out, and the archive guard proves it.
struct DebugLaunchHooksTests {
  @Test
  func `without the argument the app's deck source is left as it is`() async throws {
    let source = try FixtureDeckSource.fixtures("fixture-deck")
    let live = DebugLaunchHooks.deckSource(source, arguments: ["ChronoTarot"])
    #expect(!(live is FailFirstReadDeckSource))
    #expect(try await live.packs().count == source.packs().count)
  }

  @Test
  func `with the argument the first read fails and later reads pass through`() async throws {
    let source = try FixtureDeckSource.fixtures("fixture-deck")
    let live = DebugLaunchHooks.deckSource(source, arguments: ["ChronoTarot", DebugLaunchHooks.failFirstDeckLoad])
    await #expect(throws: DeckLibraryError.self) {
      try await live.packs()
    }
    #expect(try await live.packs().count == source.packs().count)
  }

  @Test
  func `the arguments are long enough to stay searchable text in the binary`() {
    // Swift packs a string of 15 UTF-8 bytes or fewer into the value itself,
    // where the archive guard's text search could not find it.
    #expect(DebugLaunchHooks.failFirstDeckLoad.utf8.count > 15)
    #expect(DebugLaunchHooks.holdReveal.utf8.count > 15)
    #expect(DebugLaunchHooks.inMemoryJournal.utf8.count > 15)
  }

  @Test
  func `without the in-memory argument the app opens its journal on disk`() {
    #expect(DebugLaunchHooks.journal(arguments: ["ChronoTarot", DebugLaunchHooks.holdReveal]) == nil)
  }

  /// A UI test starts from an empty journal, so it counts only its own draws.
  @Test
  func `with the in-memory argument the journal is an empty SwiftData store in memory`() async throws {
    let journal = try #require(DebugLaunchHooks.journal(arguments: ["ChronoTarot", DebugLaunchHooks.inMemoryJournal]))
    #expect(journal is SwiftDataJournalStore)
    #expect(try await journal.entries().isEmpty)
  }

  @Test
  func `without the hold argument the card's turn waits on the clock it is given`() {
    let clock = DebugLaunchHooks.turnClock(ContinuousClock(), arguments: ["ChronoTarot"])
    #expect(clock is ContinuousClock)
  }

  @Test
  func `with the hold argument the card's turn waits on a clock that holds it`() {
    let clock = DebugLaunchHooks.turnClock(
      ContinuousClock(),
      arguments: ["ChronoTarot", DebugLaunchHooks.holdReveal],
    )
    #expect(clock is HeldClock<ContinuousClock>)
  }

  /// The held clock is the turn's alone, so it holds every wait it is asked
  /// for, however short: which wait is the turn is the model's to say, not
  /// the clock's to guess from its length (re: #134).
  @Test
  func `the held clock holds every wait, however short or long`() async throws {
    let base = RecordingClock()
    let held = HeldClock(base: base)
    for wait in [Duration.zero, .milliseconds(1), Motion.morph, Motion.reveal, .seconds(60)] {
      try await held.sleep(until: held.now.advanced(by: wait), tolerance: nil)
    }
    #expect(await base.sleeps == Array(repeating: HeldClock<RecordingClock>.hold, count: 5))
    #expect(HeldClock<RecordingClock>.hold >= .seconds(3600), "a held wait outlasts any UI test")
  }

  @Test
  func `the held clock tells the time by the clock it wraps`() {
    let held = HeldClock(base: RecordingClock())
    #expect(held.now == TestInstant.zero)
    #expect(HeldClock(base: ContinuousClock()).minimumResolution == ContinuousClock().minimumResolution)
  }
}
#endif
