#if DEBUG
import DeckLibrary
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
@testable import AppShell

/// What each Debug launch hook changes in the app `live(arguments:)` builds
/// (QE-8, re: #195). `DebugLaunchHooksTests` checks each hook on its own;
/// these check that the app reads it from the arguments it was launched
/// with, so a launch that dropped them would fail here and not only in the
/// UI tests.
///
/// Every launch here is handed a journal on disk of its own, an
/// `UnavailableJournalStore` no hook builds, so a launch that lost its
/// arguments fails at once rather than opening, or waiting on, the App
/// Group container of the machine running the tests.
@MainActor
struct LiveLaunchTests {
  // MARK: Internal

  @Test
  func `a launch with no other hook builds the app's own parts`() async throws {
    let launch = Self.launch(Self.inMemory)
    #expect(launch.deckSource is BundleDeckSource)
    #expect(launch.turnClock is ContinuousClock)
    #expect(!launch.reducesMotion)
    #expect(launch.journal is SwiftDataJournalStore)
    #expect(try await launch.journal.entries().isEmpty)
  }

  @Test
  func `the failing-deck argument makes the deck source fail its first read`() {
    let launch = Self.launch(Self.inMemory + [DebugLaunchHooks.failFirstDeckLoad])
    #expect(launch.deckSource is FailFirstReadDeckSource)
  }

  @Test
  func `the hold argument holds the card's turn`() {
    let launch = Self.launch(Self.inMemory + [DebugLaunchHooks.holdReveal])
    #expect(launch.turnClock is HeldClock<ContinuousClock>)
  }

  @Test
  func `the reduce-motion argument turns Reduce Motion on`() {
    #expect(Self.launch(Self.inMemory + [DebugLaunchHooks.reduceMotion]).reducesMotion)
  }

  /// Each launch's journal is its own, in memory: what one saves, the
  /// next never sees, as it would in a journal on disk.
  @Test
  func `the in-memory argument gives each launch an empty journal of its own`() async throws {
    let first = Self.launch(Self.inMemory)
    try await first.journal.append(JournalEntry.fixture(id: SequentialIDs.id(1)))
    let second = Self.launch(Self.inMemory)
    #expect(second.journal is SwiftDataJournalStore)
    #expect(try await first.journal.entries().count == 1)
    #expect(try await second.journal.entries().isEmpty)
  }

  @Test
  func `the reversed-entry argument opens the journal holding its fixtures`() async throws {
    let launch = Self.launch([Self.app, DebugLaunchHooks.reversedJournalEntry])
    #expect(try await launch.journal.entries() == DebugLaunchHooks.reversedJournalFixtures)
  }

  /// The root is built from what the arguments chose: Reduce Motion is
  /// the root's own, and the journal is the one the Journal area lists.
  @Test
  func `the root the app runs on is built from the arguments it is launched with`() async {
    #expect(Self.root(Self.inMemory + [DebugLaunchHooks.reduceMotion]).reducesMotion)
    #expect(!Self.root(Self.inMemory).reducesMotion)

    let reversed = Self.root([Self.app, DebugLaunchHooks.reversedJournalEntry])
    await reversed.journal.load()
    // The Journal lists newest first, so the reversed entry leads.
    #expect(reversed.journal.entries == DebugLaunchHooks.reversedJournalFixtures.reversed())
  }

  // MARK: Private

  /// The program's own name, which the arguments always start with.
  private static let app = "ChronoTarot"

  /// A launch with its journal in memory and no other hook.
  private static let inMemory = [app, DebugLaunchHooks.inMemoryJournal]

  /// The journal on disk the tests hand in: one no hook builds.
  private static func onDisk() -> any JournalStore {
    UnavailableJournalStore()
  }

  /// The parts the app launched with `arguments` is built from.
  private static func launch(_ arguments: [String]) -> LiveLaunch {
    LiveLaunch(arguments: arguments, journalOnDisk: onDisk)
  }

  /// The root the app launched with `arguments` runs on.
  private static func root(_ arguments: [String]) -> CompositionRoot {
    CompositionRoot.live(arguments: arguments, journalOnDisk: onDisk)
  }
}
#endif
