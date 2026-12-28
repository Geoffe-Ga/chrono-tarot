import DeckLibrary
import DrawFeature
import Foundation
import Journal
import JournalFeature
import ReferenceFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// What a change of page does, decided in one tested place: Draw knows
/// whether it is on screen (re: #134), and Reference reads the shared deck
/// only while its page is shown, and never writes the journal (FR-REF-7).
@MainActor
struct RootPageTests {
  // MARK: Internal

  @Test
  func `the Reference and Draw areas share one deck library, so the packs are read once`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = Self.root(deckSource: source)
    await root.draw.loadDeck()
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    #expect(root.reference.status == .ready)
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
    #expect(await source.loads == 1)
  }

  @Test
  func `the app opens on Draw with nothing drawn`() throws {
    let root = try Self.root(deckSource: FixtureDeckSource.fixtures("fixture-deck"))
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.revealed == nil)
  }

  /// The root tells Draw whether its page is on screen, so its gradient
  /// rests while another page shows (re: #134). The root view calls
  /// `pageChanged()` at launch and on every change of page.
  @Test
  func `the Draw area is told it is on screen only while its page is selected`() async throws {
    let root = try Self.root(deckSource: FixtureDeckSource.fixtures("fixture-deck"))
    for area in [Area.journal, .draw, .reference, .draw] {
      root.navigation.selectedArea = area
      await root.pageChanged()
      #expect(root.draw.isOnScreen == (area == .draw), "on \(area)")
    }
  }

  @Test
  func `a source with no deck leaves Draw in its failed state`() async {
    let root = Self.root(deckSource: FixtureDeckSource(packs: []))
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .failed)
  }

  @Test
  func `browsing Reference never writes the journal`() async throws {
    let root = try Self.root(deckSource: FixtureDeckSource.fixtures("fixture-deck"))
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    let fool = try #require(CardPosition(rawValue: "major.00"))
    root.reference.open(.major)
    root.reference.open(fool)
    #expect(root.reference.detail(for: fool) != nil)
    await root.journal.load()
    #expect(root.journal.entries.isEmpty, "Reference must never record a reading (FR-REF-7)")
  }

  /// Draw reads its deck once when another page opens first, because every
  /// page wears its colours (docs/adr/0040). Reference reads only when shown.
  @Test
  func `the Reference page reads the deck only while it is shown`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = Self.root(deckSource: source)
    await root.pageChanged()
    #expect(await source.loads == 0, "on Draw, its own view reads the deck")
    for _ in 1 ... 2 {
      root.navigation.selectedArea = .journal
      await root.pageChanged()
    }
    #expect(root.reference.status == .loading, "a page nobody opened must not read the deck")
    #expect(await source.loads == 1, "Draw's one read, for the look")
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    #expect(root.reference.status == .ready)
    #expect(!root.draw.isOnScreen, "one call both loads Reference and rests Draw")
    #expect(await source.loads == 1, "the library keeps the deck Draw read")
  }

  /// The Journal is reloaded at launch and on every page and save, but it
  /// reads the decks for its thumbnails only while its page is shown, so a
  /// failure meant for Draw's first read is never used up by a Journal no
  /// one opened (QE-8, the deck-failure UI test).
  @Test
  func `the Journal reads the decks only while it is shown`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let journal = InMemoryJournalStore()
    try await journal.append(JournalEntry.fixture())
    let root = Self.root(deckSource: source, journal: journal)
    for area in [Area.draw, .reference] {
      root.navigation.selectedArea = area
      await root.reloadJournal()
    }
    #expect(root.journal.entries == [JournalEntry.fixture()], "the entries are read on any page")
    #expect(await source.loads == 0, "a Journal nobody opened must not read the decks")
    #expect(root.journal.thumbnail(for: JournalEntry.fixture()) == nil)
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    #expect(await source.loads == 1)
    #expect(root.journal.thumbnail(for: JournalEntry.fixture()) != nil)
  }

  /// With the Journal off screen, a change of page or a save reads only its
  /// newest page, however far the wearer had scrolled; on screen, every
  /// entry loaded is read again (re: #182).
  @Test
  func `the Journal reads every entry loaded only while it is shown`() async throws {
    let journal = ScriptedJournalStore()
    for number in 1 ... 120 {
      try await journal.append(JournalEntry.fixture(
        id: SequentialIDs.id(UInt64(number)),
        drawnAt: Date(timeIntervalSince1970: Double(number)),
      ))
    }
    let root = try Self.root(deckSource: FixtureDeckSource.fixtures("fixture-deck"), journal: journal)
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    await root.journal.loadMore()
    for area in [Area.draw, .reference, .draw, .journal] {
      root.navigation.selectedArea = area
      await root.reloadJournal()
    }
    #expect(await journal.pageReads.map(\.limit) == [50, 50, 50, 50, 50, 100])
    #expect(await journal.pageReads.map(\.offset) == [0, 50, 0, 0, 0, 0])
    #expect(root.journal.entries.count == 100, "the wearer comes back to the list as they left it")
  }

  /// The Journal's reloads are decided in `reloadJournal()`, which the tests
  /// above prove; the root view must call it, keyed on the reload key.
  @Test
  func `the root view reloads the Journal through reloadJournal`() throws {
    let lines = try Self.rootViewLines
    #expect(lines.contains(".task(id: root.journalReloadKey) { await root.reloadJournal() }"))
    #expect(!lines.contains { $0.contains("journal.load(") }, "the view never loads the Journal directly")
  }

  @Test
  func `every change of page and every Retry on Reference changes the page key`() async {
    let root = Self.root(deckSource: FixtureDeckSource(packs: []))
    var keys = [root.pageKey]
    for area in [Area.journal, .reference] {
      root.navigation.selectedArea = area
      keys.append(root.pageKey)
    }
    await root.pageChanged()
    #expect(root.reference.status == .failed)
    root.reference.requestRetry()
    keys.append(root.pageKey)
    #expect(Set(keys).count == keys.count, "each change must run the page reactions again")
    #expect(root.pageKey == PageChange(
      area: .reference,
      referenceAttempt: 1,
      activeDeckID: nil,
      ownedDeckIDs: [],
      journalDeletes: 0,
    ))
  }

  /// The page reactions are decided in `pageChanged()`, which the tests
  /// above prove. The root view must call it, keyed on `pageKey`, and must
  /// call nothing else on a change of page, or a reaction could be wired in
  /// the view, untested, and lost in a merge (re: #134, #154).
  @Test
  func `the root view runs the page reactions through pageChanged alone`() throws {
    let lines = try Self.rootViewLines
    #expect(lines.contains(".task(id: root.pageKey) { await root.pageChanged() }"))
    #expect(!lines.contains { $0.contains(".onChange(") }, "page reactions go through pageChanged(), not onChange")
  }

  // MARK: Private

  /// A fixed gregorian calendar in GMT (ARCH-6, QE-7).
  private static let calendar: Calendar = {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .gmt
    return gregorian
  }()

  /// RootView's trimmed lines, for the guard on its wiring.
  private static var rootViewLines: [String] {
    get throws {
      try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    }
  }

  /// A root over `deckSource` and `journal`, with every other dependency fixed.
  private static func root(
    deckSource: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
  ) -> CompositionRoot {
    CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: deckSource,
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
