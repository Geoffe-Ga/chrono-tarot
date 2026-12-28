#if DEBUG
import DeckLibrary
import DeckStore
import DesignSystem
import Foundation
import Journal
import TarotCore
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
    #expect(DebugLaunchHooks.reversedJournalEntry.utf8.count > 15)
    #expect(DebugLaunchHooks.reduceMotion.utf8.count > 15)
    #expect(DebugLaunchHooks.openOn.utf8.count > 15)
    #expect(DebugLaunchHooks.ownPremiumTestDeck.utf8.count > 15)
    #expect(DebugLaunchHooks.storeKit.utf8.count > 15)
  }

  @Test(arguments: [("reference", Area.reference), ("draw", .draw), ("journal", .journal)])
  func `the open-on argument names the page the app opens on`(name: String, area: Area) {
    #expect(DebugLaunchHooks.opensOn(arguments: ["ChronoTarot", DebugLaunchHooks.openOn, name]) == area)
    #expect(DebugLaunchHooks.openOn == "-ChronoTarotUITestOpenOn")
  }

  /// The app opens on Draw (docs/SPEC.md 6.1) unless a launch names another
  /// page: a name without the argument, the argument without a name, and a
  /// name that is no page all leave it there.
  @Test(arguments: [[], ["journal"], [DebugLaunchHooks.openOn], [DebugLaunchHooks.openOn, "Journal"]])
  func `an absent or unknown page opens the app on Draw`(arguments: [String]) {
    #expect(DebugLaunchHooks.opensOn(arguments: ["ChronoTarot"] + arguments) == .draw)
  }

  /// A Debug build lists the premium test deck as not owned unless a UI test
  /// asks to own it (IAP-11).
  @Test
  func `the wearer owns the premium test deck only with its argument`() async {
    #expect(await DebugLaunchHooks.entitlements(arguments: ["ChronoTarot"]).ownedDecks(among: []) == .known([]))
    let owning = DebugLaunchHooks.entitlements(arguments: ["ChronoTarot", DebugLaunchHooks.ownPremiumTestDeck])
    #expect(await owning.ownedDecks(among: []) == .known(["premium-test"]))
  }

  /// A Debug build charges nobody unless a launch asks for the App Store
  /// (IAP-9), which wins over a deck owned without a purchase.
  @Test
  func `a Debug build buys from StoreKit only with its argument`() {
    #expect(DebugLaunchHooks.entitlements(arguments: ["ChronoTarot"]) is FakeEntitlementProvider)
    let arguments = ["ChronoTarot", DebugLaunchHooks.ownPremiumTestDeck, DebugLaunchHooks.storeKit]
    #expect(DebugLaunchHooks.entitlements(arguments: arguments) is StoreKitEntitlementProvider)
  }

  /// So a Debug build shows a price on the test deck's page, which the app
  /// got from a store, as Release gets its own from StoreKit.
  @Test
  func `the premium test deck has a price in a Debug build`() async {
    let store = DebugLaunchHooks.entitlements(arguments: ["ChronoTarot"])
    let product = DeckProduct(deckID: DebugLaunchHooks.premiumTestDeck, productID: "any")
    #expect(await store.price(of: product) == DebugLaunchHooks.premiumTestPrice)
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

  /// A UI test that needs a reversed entry gets one without a seed (QE-8):
  /// the journal is in memory and holds one card upright and then reversed,
  /// fixed in every field, so nothing comes from the wall clock or the
  /// generator (QE-7).
  @Test
  func `with the reversed-entry argument the journal holds one card upright and then reversed`() async throws {
    let journal = try #require(
      DebugLaunchHooks.journal(arguments: ["ChronoTarot", DebugLaunchHooks.reversedJournalEntry]),
    )
    let entries = try await journal.entries()
    #expect(entries == DebugLaunchHooks.reversedJournalFixtures)
    #expect(entries.map(\.orientation) == [.upright, .reversed])
    #expect(entries.map(\.cardTitle) == ["The Fool", "The Fool"])
    #expect(entries.map(\.deckName) == ["Development Deck", "Development Deck"])
    #expect(entries.map(\.position) == [CardPosition.allCases[0], CardPosition.allCases[0]])
    #expect(entries.allSatisfy { $0.timeZoneID == "UTC" && $0.kind == .ordinary && $0.note == nil })
    #expect(Set(entries.map(\.id)).count == 2)
  }

  /// The fixtures are fixed, never read from the wall clock: the reversed
  /// entry is drawn a minute after the upright one, so it lists first in a
  /// newest-first Journal.
  @Test
  func `the reversed-entry fixtures are the same on every launch`() async throws {
    let first = try #require(DebugLaunchHooks.journal(arguments: [DebugLaunchHooks.reversedJournalEntry]))
    let second = try #require(DebugLaunchHooks.journal(arguments: [DebugLaunchHooks.reversedJournalEntry]))
    #expect(try await first.entries() == second.entries())
    #expect(DebugLaunchHooks.reversedJournalFixtures.map(\.drawnAt) == [
      Date(timeIntervalSince1970: 1_767_225_600),
      Date(timeIntervalSince1970: 1_767_225_660),
    ])
  }

  /// The hook implies the in-memory journal, so a UI test passing both, or
  /// only the reversed one, never writes to the journal on disk.
  @Test
  func `the reversed-entry argument wins over the bare in-memory argument`() async throws {
    let journal = try #require(DebugLaunchHooks.journal(
      arguments: [DebugLaunchHooks.inMemoryJournal, DebugLaunchHooks.reversedJournalEntry],
    ))
    #expect(journal is PrefilledJournalStore)
    #expect(try await journal.entries() == DebugLaunchHooks.reversedJournalFixtures)
  }

  /// A draw still saves after the fixtures, and the store contract holds:
  /// a fixture's id is refused as a duplicate and the fixture is unchanged
  /// (ADR-0024).
  @Test
  func `with the reversed-entry argument a draw saves and a fixture's id is refused`() async throws {
    let journal = try #require(DebugLaunchHooks.journal(arguments: [DebugLaunchHooks.reversedJournalEntry]))
    let fixtures = DebugLaunchHooks.reversedJournalFixtures
    let drawn = JournalEntry.fixture(id: SequentialIDs.id(7), drawnAt: Date(timeIntervalSince1970: 1_767_225_720))
    try await journal.append(drawn)
    #expect(try await journal.entries() == fixtures + [drawn])

    for fixture in fixtures {
      let clash = JournalEntry.fixture(id: fixture.id, cardTitle: "The Magician")
      await #expect(throws: JournalError.duplicate) {
        try await journal.append(clash)
      }
    }
    await #expect(throws: JournalError.duplicate) {
      try await journal.append(drawn)
    }
    #expect(try await journal.entries() == fixtures + [drawn])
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
