#if DEBUG
import DeckLibrary
import DeckStore
import Foundation
import Journal
import TarotCore

/// Launch arguments that only Debug builds read, so a UI test can reach a
/// state the bundled decks never produce on their own (QE-8).
///
/// The whole file is compiled out of Release. scripts/ci/archive_guard.py
/// fails a Release archive whose watch app contains the argument's text, so
/// a hook that leaks into Release is caught before it ships.
enum DebugLaunchHooks {
  // MARK: Internal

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

  /// Keeps the journal in memory for the launch, as `inMemoryJournal` does,
  /// and opens it already holding `reversedJournalFixtures`: one card drawn
  /// upright and then reversed. A UI test can then check how the Journal
  /// shows a reversed entry without seeding the draw, which the app never
  /// allows (QE-8, RNG-1, RNG-6). The archive guard searches for this exact
  /// text.
  static let reversedJournalEntry = "-ChronoTarotUITestReversedJournalEntry"

  /// Turns Reduce Motion on below the app's root for the launch, whatever
  /// the simulator's setting, so a UI test runs the cross-fades that stand
  /// in for the morph and the turns (QE-8, UX-2). The root sets the value
  /// every view reads through `\.accessibilityReduceMotion`
  /// (`ReduceMotionLaunch`), so no feature has a flag of its own. The
  /// archive guard searches for this exact text.
  static let reduceMotion = "-ChronoTarotUITestReduceMotion"

  /// Opens the app on the page named by the argument after it,
  /// `reference`, `draw` or `journal`, so a UI test of a page starts there
  /// rather than depending on a swipe it does not test (QE-8, re: #217).
  /// The archive guard searches for this exact text.
  static let openOn = "-ChronoTarotUITestOpenOn"

  /// Makes the wearer own the premium test deck for the launch, so a UI test
  /// can choose it with no purchase (IAP-11, docs/adr/0030). Without it a
  /// Debug build lists that deck as not owned. The archive guard searches for
  /// this exact text.
  static let ownPremiumTestDeck = "-ChronoTarotUITestOwnPremiumTestDeck"

  /// Has the Debug build ask StoreKit what the wearer owns and buy from it,
  /// as Release does, in place of the fake store. It is for a run by hand, in
  /// the sandbox or from Xcode with a StoreKit configuration, never for a UI
  /// test: what is bought outlives the launch (IAP-9, docs/adr/0037). The
  /// archive guard searches for this exact text.
  static let storeKit = "-ChronoTarotUITestStoreKit"

  /// The identifier of the generated premium deck Debug builds bundle
  /// (DevelopmentDecks/premium-test).
  static let premiumTestDeck = "premium-test"

  /// What the fake store says that deck costs. Nothing is charged: buying it
  /// in a Debug build makes it owned until the app closes.
  static let premiumTestPrice = "$0.00"

  /// The entries `reversedJournalEntry` opens the journal with: The Fool from
  /// the development pack, drawn upright and, a minute later, reversed, so
  /// the reversed entry is the newer. Every field is fixed, with nothing from
  /// the wall clock or the generator (QE-7), so each launch shows the same
  /// two rows.
  static let reversedJournalFixtures: [JournalEntry] = [
    fixture(
      number: 1,
      orientation: .upright,
      drawnAt: Date(timeIntervalSince1970: 1_767_225_600),
      meaning: "New beginnings, spontaneity, a leap of faith.",
    ),
    fixture(
      number: 2,
      orientation: .reversed,
      drawnAt: Date(timeIntervalSince1970: 1_767_225_660),
      meaning: "Recklessness, hesitation, a leap not yet taken.",
    ),
  ]

  /// A journal in memory when the app was launched with `inMemoryJournal`
  /// or `reversedJournalEntry`, the latter holding its fixtures, or `nil`,
  /// and the app opens its journal on disk. If SwiftData cannot make one in
  /// memory, the journal is unavailable, as one on disk that cannot be
  /// opened would be.
  static func journal(arguments: [String]) -> (any JournalStore)? {
    let prefilled = arguments.contains(reversedJournalEntry)
    guard prefilled || arguments.contains(inMemoryJournal) else {
      return nil
    }

    let store: any JournalStore
    do {
      store = try SwiftDataJournalStore.inMemory()
    } catch {
      store = UnavailableJournalStore()
    }
    return prefilled ? PrefilledJournalStore(wrapping: store, entries: reversedJournalFixtures) : store
  }

  /// The store the app buys from: StoreKit when it was launched with
  /// `storeKit`, and otherwise the fake, whose wearer owns the premium test
  /// deck when it was launched with `ownPremiumTestDeck` and nothing if not.
  static func entitlements(arguments: [String]) -> any EntitlementProvider {
    guard !arguments.contains(storeKit) else {
      return StoreKitEntitlementProvider(storefront: StoreKitStorefront())
    }

    return FakeEntitlementProvider(
      owned: arguments.contains(ownPremiumTestDeck) ? [premiumTestDeck] : [],
      prices: [premiumTestDeck: premiumTestPrice],
    )
  }

  /// Whether the app was launched with `reduceMotion`, so the root turns
  /// Reduce Motion on for every view below it.
  static func reducesMotion(arguments: [String]) -> Bool {
    arguments.contains(reduceMotion)
  }

  /// The page the app opens on: the one named after `openOn`, or Draw, as
  /// for a wearer (docs/SPEC.md 6.1), when the argument is absent or names
  /// no page.
  static func opensOn(arguments: [String]) -> Area {
    guard let name = arguments.drop(while: { $0 != openOn }).dropFirst().first else {
      return .draw
    }

    return pages[name] ?? .draw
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

  // MARK: Private

  /// What `openOn` calls each page.
  private static let pages: [String: Area] = ["reference": .reference, "draw": .draw, "journal": .journal]

  /// One of `reversedJournalFixtures`: entry `number` of The Fool, lying
  /// `orientation`, drawn at `drawnAt` in UTC, meaning `meaning`. Its id is
  /// fixed, and `number` alone tells the two apart.
  private static func fixture(
    number: UInt8,
    orientation: Orientation,
    drawnAt: Date,
    meaning: String,
  ) -> JournalEntry {
    JournalEntry(
      id: UUID(uuid: (0x0D, 0x5B, 0x4C, 0x6E, 0x01, 0x71, 0x4A, 0x11, 0x9E, 0x01, 0, 0, 0, 0, 0, number)),
      position: CardPosition.allCases[0],
      orientation: orientation,
      drawnAt: drawnAt,
      timeZoneID: "UTC",
      deckID: "development",
      deckName: "Development Deck",
      cardTitle: "The Fool",
      meaning: meaning,
      kind: .ordinary,
      note: nil,
    )
  }
}
#endif
