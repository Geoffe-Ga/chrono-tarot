import AppIntents
import DeckLibrary
import DecksFeature
import DeckStore
import Foundation
import Journal
import JournalFeature
import ReferenceFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell
@testable import DrawFeature

/// A deck chosen in the Decks list is the one Draw and Reference use at once,
/// and after a relaunch, while cards already drawn keep their own deck
/// (FR-DECK-2, docs/adr/0030). Every root here is over the two packs a Debug
/// build bundles, read from the repository.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ActiveDeckChangeTests {
  // MARK: Internal

  @Test
  func `choosing an owned deck changes Draw and Reference, and still holds after a relaunch`() async throws {
    let settings = InMemorySettingsStore()
    let root = Self.root(owned: [Self.premium], settings: settings)
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Development Deck"))
    // Reference has read the old deck, so it must be told to read again.
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    #expect(try Self.referenceDeck(of: root) == "development")
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    await Self.choose(Self.premium, in: root)
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Premium Test Deck"))
    await root.draw.draw()
    #expect(root.draw.revealedCard?.deckName == "Premium Test Deck")
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    #expect(try Self.referenceDeck(of: root) == Self.premium)

    let relaunched = Self.root(owned: [Self.premium], settings: settings)
    await relaunched.draw.loadDeck()
    #expect(relaunched.draw.deckStatus == .ready(name: "Premium Test Deck"))
    relaunched.navigation.selectedArea = .reference
    await relaunched.pageChanged()
    #expect(try Self.referenceDeck(of: relaunched) == Self.premium)
  }

  @Test
  func `the card on show and the entries in the journal keep the deck they were drawn from`() async throws {
    let journal = InMemoryJournalStore()
    let root = Self.root(owned: [Self.premium], journal: journal)
    await root.draw.draw()
    let shown = try #require(root.draw.revealedCard)
    let entries = await journal.entries()
    #expect(entries.map(\.deckID) == ["development"])
    await Self.choose(Self.premium, in: root)
    await root.draw.loadDeck()
    #expect(root.draw.revealedCard == shown)
    #expect(await journal.entries() == entries)
    await root.journal.load()
    let entry = try #require(root.journal.entries.first)
    #expect(root.journal.thumbnail(for: entry)?.url.pathComponents.contains("development") == true)
    root.draw.returnToDrawControl()
    await root.draw.draw()
    #expect(await journal.entries().map(\.deckID).sorted() == ["development", Self.premium])
  }

  /// FR-DECK-2 names the intents too. The relaunched root never opens
  /// Settings, as when Siri starts the app, so the intent's draw follows the
  /// stored choice alone.
  @Test
  func `a draw by the intent comes from the deck the wearer chose, at once and after a relaunch`() async {
    let settings = InMemorySettingsStore()
    let journal = InMemoryJournalStore()
    let root = Self.root(owned: [Self.premium], journal: journal, settings: settings)
    _ = await Self.intent(on: root).perform()
    #expect(await journal.entries().map(\.deckID) == ["development"])
    await Self.choose(Self.premium, in: root)
    _ = await Self.intent(on: root).perform()
    #expect(await journal.entries().map(\.deckID).sorted() == ["development", Self.premium])

    let later = InMemoryJournalStore()
    let relaunched = Self.root(owned: [Self.premium], journal: later, settings: settings)
    _ = await Self.intent(on: relaunched).perform()
    #expect(await later.entries().map(\.deckID) == [Self.premium])
  }

  @Test
  func `a new active deck changes the page key, and Draw is told of it once`() async {
    let root = Self.root(owned: [Self.premium])
    await root.decks.load()
    await root.pageChanged()
    let key = root.pageKey
    let attempt = root.draw.deckLoadAttempt
    await root.pageChanged()
    #expect(root.draw.deckLoadAttempt == attempt, "a change of page alone is no change of deck")
    root.decks.requestChoice(of: Self.premium)
    await root.decks.completeChoice()
    #expect(root.pageKey != key, "the root view's task is keyed on it")
    await root.pageChanged()
    #expect(root.draw.deckLoadAttempt == attempt + 1)
  }

  /// A refund while the app runs: the deck in use is taken away, and every
  /// area is back on the free deck with no relaunch (IAP-4). The
  /// wearer is told too (``LostDeckRootTests``).
  @Test
  func `losing the active deck while the app runs brings back the free deck`() async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let settings = InMemorySettingsStore(choices: [.activeDeck: Self.premium])
    let root = Self.root(entitlements: entitlements, settings: settings)
    await root.decks.load()
    #expect(root.decks.activeDeckID == Self.premium)
    async let following: Void = root.followEntitlements()
    try await waitUntil("the app follows the entitlements") { await entitlements.listenerCount >= 1 }
    await entitlements.setOwned([])
    try await waitUntil("the deck lost is no longer active") { root.decks.activeDeckID != Self.premium }
    await entitlements.finish()
    await following
    #expect(root.decks.activeDeckID == "development")
    await root.pageChanged()
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Development Deck"))
    #expect(await settings.value(of: .activeDeck) == Self.premium, "the wearer's choice is kept")
  }

  /// The interface's colours follow the deck with nothing but the root's own
  /// task: Draw's view may not run its load behind another page (DS-6,
  /// docs/adr/0040).
  @Test
  func `choosing a deck, and losing it with the Journal showing, changes the look`() async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let root = Self.root(entitlements: entitlements, settings: InMemorySettingsStore())
    await root.draw.loadDeck()
    let free = try #require(root.draw.interfaceLook)
    await Self.choose(Self.premium, in: root)
    let chosen = try #require(root.draw.interfaceLook)
    #expect(chosen != free)

    root.navigation.selectedArea = .journal
    await root.pageChanged()
    await entitlements.setOwned([])
    await root.decks.load()
    await root.pageChanged()
    #expect(root.draw.interfaceLook == free)
  }

  /// A widget's link opens the Journal, perhaps before Draw has read a deck.
  @Test(arguments: [Area.reference, .journal])
  func `a page opened before Draw has read its deck still wears the look`(area: Area) async {
    let root = Self.root(owned: [])
    root.navigation.selectedArea = area
    await root.pageChanged()
    #expect(root.draw.interfaceLook != nil)
  }

  /// Draw's own view reads its deck, once, and a deck that failed waits for
  /// the wearer's Retry, or for Draw to be opened again (FR-DRAW-8).
  @Test
  func `a change of page reads no deck for Draw's own page, nor one that failed`() async {
    let root = Self.root(owned: [])
    await root.pageChanged()
    #expect(root.draw.interfaceLook == nil, "Draw's view loads it")

    // Its second read would succeed, so a read nobody asked for shows.
    let source = FailFirstReadDeckSource(wrapping: BundleDeckSource(roots: [Repository.developmentDecks]))
    let failed = Self.root(owned: [], source: source)
    await failed.draw.loadDeck()
    let status = failed.draw.deckStatus
    failed.navigation.selectedArea = .journal
    await failed.pageChanged()
    #expect(status == .failed)
    #expect(failed.draw.deckStatus == .failed)
  }

  @Test
  func `the root view puts the active deck's look on every area`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    let body = try #require(Repository.block(startingWith: "public var body", in: lines))
    let look = try #require(body.firstIndex(of: ".deckLook(draw.interfaceLook)"))
    let notice = try #require(body.firstIndex(of: ".modifier(LostDeckAlert(root: root))"))
    #expect(look < notice, "outside the look, the notice's button keeps the system's colours")
  }

  /// The root view must run both, or nothing above reaches the screen.
  @Test
  func `the root view follows the entitlements and hands Settings the decks and About`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    #expect(lines.contains(".task { await root.followEntitlements() }"))
    #expect(lines.contains("SettingsView(model: settings, decks: decks, about: root.about)"))
  }

  // MARK: Private

  private static let premium = "premium-test"

  /// Chooses the deck in the Decks list as the wearer does, then runs what
  /// the root view runs when the page key changes.
  private static func choose(_ id: String, in root: CompositionRoot) async {
    await root.decks.load()
    root.decks.requestChoice(of: id)
    await root.decks.completeChoice()
    await root.pageChanged()
  }

  /// The draw intent, set to draw through `root`, with a dependency manager
  /// of its own so tests running at once never share one.
  private static func intent(on root: CompositionRoot) -> DrawCardIntent {
    let intent = DrawCardIntent(manager: AppDependencyManager())
    intent.draws = root.intents
    return intent
  }

  /// The deck whose art Reference shows for the Fool.
  private static func referenceDeck(of root: CompositionRoot) throws -> String {
    let fool = try #require(root.reference.rows(in: .major).first)
    return fool.thumbnailURL.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
  }

  private static func root(
    owned: Set<String>,
    journal: any JournalStore = InMemoryJournalStore(),
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    source: any DeckSource = BundleDeckSource(roots: [Repository.developmentDecks]),
  ) -> CompositionRoot {
    root(entitlements: FakeEntitlementProvider(owned: owned), settings: settings, journal: journal, source: source)
  }

  private static func root(
    entitlements: any EntitlementProvider,
    settings: InMemorySettingsStore,
    journal: any JournalStore = InMemoryJournalStore(),
    source: any DeckSource = BundleDeckSource(roots: [Repository.developmentDecks]),
  ) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: source,
      entitlements: entitlements,
      journal: journal,
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
