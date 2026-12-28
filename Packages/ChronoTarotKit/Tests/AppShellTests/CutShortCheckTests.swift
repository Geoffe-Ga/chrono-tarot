import DecksFeature
import DesignSystem
import DrawFeature
import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell
@testable import JournalFeature
@testable import ReferenceFeature

/// Every place the app asks the deck library, with the check of what is
/// owned cut short before the store has ever given a whole answer
/// (docs/adr/0037). The wearer owns the premium deck and chose it. A
/// cancelled task shows no error and no wrong deck, and the next one works.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct CutShortCheckTests {
  @Test
  func `a draw shows no failure and saves nothing, and the next draw comes from the chosen deck`() async throws {
    let journal = InMemoryJournalStore()
    let (root, store) = StoreRoots.launch(journal: journal)
    root.draw.requestDraw()
    try await store.cutShort { await root.draw.completeRequestedDraw() }
    #expect(root.draw.deckStatus == .loading)
    #expect(!root.draw.isDrawing, "the wearer can draw again")
    #expect(await journal.entries().isEmpty)
    await root.draw.draw()
    #expect(root.draw.revealedCard != nil)
    #expect(await journal.entries().map(\.deckID) == [StoreRoots.premium])
  }

  /// What is owned is asked once, for the deck and the card's picture
  /// together, and that check is cut short. A draw the wearer asked for goes
  /// through all the same.
  @Test
  func `once the store has answered, a draw cut short is still saved and shown with its picture`() async throws {
    let journal = InMemoryJournalStore()
    let (root, store) = StoreRoots.launch(journal: journal)
    await root.draw.loadDeck()
    root.draw.requestDraw()
    let asked = await store.readCount
    try await store.cutShort { await root.draw.completeRequestedDraw() }
    #expect(await store.readCount == asked + 1, "once, for the deck and the picture")
    #expect(await journal.entries().map(\.deckID) == [StoreRoots.premium])
    #expect(root.draw.revealedCard?.imageURL?.pathComponents.contains(StoreRoots.premium) == true)
  }

  /// Its picture would be missing until the card was put away.
  @Test
  func `today's card is not shown without its picture, and the next tap shows it whole`() async throws {
    let journal = InMemoryJournalStore()
    let (earlier, _) = StoreRoots.launch(journal: journal)
    await earlier.pageChanged()
    earlier.draw.requestCardOfTheDay()
    await earlier.draw.completeRequestedDraw()
    #expect(await journal.entries().map(\.deckID) == [StoreRoots.premium])

    let (root, store) = StoreRoots.launch(journal: journal)
    root.draw.requestCardOfTheDay()
    try await store.cutShort { await root.draw.completeRequestedDraw() }
    #expect(root.draw.phase == .idle)
    #expect(root.draw.revealedCard == nil)
    #expect(!root.draw.showsDailyUnreadable)
    #expect(!root.draw.isDrawing)
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    #expect(root.draw.revealedCard?.imageURL != nil)
    #expect(await journal.entries().count == 1)
  }

  @Test
  func `the reference goes on loading, and reads the chosen deck when it is next asked`() async throws {
    let (root, store) = StoreRoots.launch()
    try await store.cutShort { await root.reference.load() }
    #expect(root.reference.status == .loading)
    #expect(root.reference.groups.isEmpty)
    await root.reference.load()
    #expect(root.reference.status == .ready)
    let card = try #require(root.reference.detail(for: CardPosition.allCases[40]))
    #expect(card.imageURL.pathComponents.contains(StoreRoots.premium))
    #expect(root.reference.lockedDecks.isEmpty)
  }

  /// Settings closes as its list is read. The app hears that nothing is known
  /// yet, and reads the list itself.
  @Test
  func `the Decks list goes on loading, and is read with nobody asking again`() async throws {
    let (root, store) = StoreRoots.launch()
    let following = try await StoreRoots.follow(root, store)
    try await store.cutShort { await root.decks.load() }
    try await waitUntil("the list is read") { root.decks.status == .ready }
    #expect(root.decks.activeDeckID == StoreRoots.premium)
    #expect(root.decks.ownedDeckIDs == ["development", StoreRoots.premium])
    following.cancel()
  }

  /// A deck can be chosen only from a list that was read whole.
  @Test
  func `a choice of deck cut short is made`() async throws {
    let store = StoreRoots.store(owned: [StoreRoots.productID])
    let settings = InMemorySettingsStore()
    let root = StoreRoots.root(store, settings: settings)
    await root.decks.load()
    root.decks.requestChoice(of: StoreRoots.premium)
    try await store.cutShort { await root.decks.completeChoice() }
    #expect(await settings.value(of: .activeDeck) == StoreRoots.premium)
    #expect(root.decks.activeDeckID == StoreRoots.premium)
  }

  @Test
  func `the Journal keeps no missing art for a row or a detail, and finds it when next asked`() async throws {
    let journal = InMemoryJournalStore()
    let (earlier, _) = StoreRoots.launch(journal: journal)
    await earlier.draw.draw()
    let entry = try #require(await journal.entries().first)

    let (root, store) = StoreRoots.launch(journal: journal)
    try await store.cutShort { await root.journal.load() }
    root.journal.open(entry)
    try await store.cutShort { await root.journal.findArt(forDetail: entry.id) }
    #expect(root.journal.art.isEmpty)
    #expect(root.journal.detailArt.isEmpty)
    await root.journal.load()
    #expect(root.journal.thumbnail(for: entry) != nil)
    await root.journal.findArt(forDetail: entry.id)
    guard case let .found(art) = root.journal.detailArt[entry.id] else {
      Issue.record("the detail's art was not found")
      return
    }

    #expect(art.imageURL != nil)
  }

  /// The system drops the answer of an intent it cancels, so it is enough
  /// that none of them ends the app or is kept.
  @Test
  func `an intent cut short leaves nothing behind, and the next answers from the chosen deck`() async throws {
    let journal = InMemoryJournalStore()
    let (root, store) = StoreRoots.launch(journal: journal)
    let card = "major.00"
    _ = try await store.cutShort { await root.intents.draw() }
    _ = try await store.cutShort { await root.lookups.meaning(ofCard: card) }
    _ = try await store.cutShort { await root.lookups.cards(withIDs: [card]) }
    await #expect(throws: CardQueryError.self) {
      try await store.cutShort { try await root.lookups.allCards() }
    }
    #expect(await journal.entries().isEmpty)
    #expect(root.intents.savedDraws == 0)
    #expect(try await root.lookups.allCards().count == 78)
    #expect(await root.lookups.meaning(ofCard: card) != IntentLookupAnswer.deckFailed)
    _ = await root.intents.draw()
    #expect(await journal.entries().map(\.deckID) == [StoreRoots.premium])
  }

  /// The page's task is cancelled whenever what is owned or active changes,
  /// so it may be cut short just as Draw reads the new deck for its colours
  /// (docs/adr/0040). The task that follows it is not told of a new deck, so
  /// this read has to find it, from what the store said last.
  @Test
  func `a new deck's look is read though the page's task is cut short`() async throws {
    let (root, store) = StoreRoots.launch()
    root.navigation.selectedArea = .journal
    await root.decks.load()
    root.decks.requestChoice(of: "development")
    await root.decks.completeChoice()
    await root.pageChanged()
    let free = try #require(root.draw.interfaceLook)

    root.decks.requestChoice(of: StoreRoots.premium)
    await root.decks.completeChoice()
    try await store.cutShort { await root.pageChanged() }
    let look = try #require(root.draw.interfaceLook)
    #expect(look != free)
  }

  /// What the list says changes ``CompositionRoot/pageKey``, which cancels the
  /// page's own read. That read tells nobody, so it ends there.
  @Test
  func `one check cut short has the decks read once more, and one after that has nothing read again`() async throws {
    let (root, store) = StoreRoots.launch()
    root.navigation.selectedArea = .reference
    let following = try await StoreRoots.follow(root, store)
    let key = root.pageKey
    try await store.cutShort { await root.pageChanged() }
    try await waitUntil("the decks are read again") { root.decks.activeDeckID != nil }
    #expect(await store.readCount == 2, "the one cut short, and the app's own")
    #expect(root.pageKey != key, "the page's task starts again")
    try await store.cutShort { await root.pageChanged() }
    // Ends once it has dealt with everything it was told.
    following.cancel()
    try await following.value("the root has stopped following")
    #expect(await store.readCount == 3, "Draw's alone, for the look: the page's next task reads Reference")
    #expect(root.reference.status == .loading)
    await root.pageChanged()
    #expect(root.reference.status == .ready)
  }
}
