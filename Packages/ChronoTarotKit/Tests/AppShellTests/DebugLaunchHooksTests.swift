#if DEBUG
import DeckLibrary
import DesignSystem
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
  }

  @Test
  func `without the hold argument the reveal waits on the clock it is given`() {
    let clock = DebugLaunchHooks.revealClock(ContinuousClock(), arguments: ["ChronoTarot"])
    #expect(clock is ContinuousClock)
  }

  /// The held clock lets the orb's morph run at its own length and holds the
  /// card's turn, so a UI test's skipping tap lands while the card itself is
  /// turning over, after the morph (UX-1).
  @Test
  func `the held clock holds the turn but not the morph`() {
    #expect(!HeldClock.holds(Motion.morph))
    #expect(HeldClock.holds(Motion.reveal))
  }

  @Test
  func `with the hold argument the reveal waits on a clock that holds it`() {
    let clock = DebugLaunchHooks.revealClock(
      ContinuousClock(),
      arguments: ["ChronoTarot", DebugLaunchHooks.holdReveal],
    )
    #expect(clock is HeldClock)
  }
}
#endif
