import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

// MARK: - DrawModelTests

@MainActor
struct DrawModelTests {
  // MARK: Internal

  @Test
  func `nothing is revealed before the first draw and the deck is not yet loaded`() {
    let model = makeModel(journal: InMemoryJournalStore())
    #expect(model.revealed == nil)
    #expect(model.revealedTitle == nil)
    #expect(model.saveStatus == .notDrawn)
    #expect(model.deckStatus == .loading)
    #expect(!model.isDrawing)
  }

  @Test
  func `loading the deck names it`() async {
    let model = makeModel(journal: InMemoryJournalStore())
    await model.loadDeck()
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
  }

  @Test
  func `the deck is fetched once, however often the model loads or draws`() async {
    let fetches = FetchCounter()
    let model = DrawModel(
      deck: {
        await fetches.increment()
        return try await FixtureDeckSource.deck("fixture-deck")
      },
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
    await model.loadDeck()
    await model.loadDeck()
    await model.draw()
    #expect(await fetches.count == 1)
  }

  @Test
  func `a deck that fails to load is a state, and a draw then reveals nothing`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeFailingModel(journal: journal)
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    await model.draw()
    #expect(model.revealed == nil)
    #expect(model.saveStatus == .notDrawn)
    #expect(!model.isDrawing)
    #expect(try await journal.entries().isEmpty)
  }

  @Test
  func `a deck that failed to load cannot be drawn from, and is not reloaded behind the wearer's back`() async {
    let fetches = FetchCounter()
    let model = DrawModel(
      deck: {
        await fetches.increment()
        throw DeckUnavailable()
      },
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
    #expect(model.canDraw, "a deck still loading can be drawn from: the draw waits for it")
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    #expect(!model.canDraw)
    model.requestDraw()
    #expect(!model.isDrawing, "a request with no deck should be refused, not queued")
    await model.draw()
    await model.loadDeck()
    #expect(await fetches.count == 1, "retrying is #31's explicit action, never a side effect of a tap")
    #expect(model.deckStatus == .failed)
  }

  @Test
  func `a draw appends the drawn card to the journal`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    await model.draw()
    let revealed = try #require(model.revealed)
    let title = try #require(model.revealedTitle)
    let entries = try await journal.entries()
    #expect(entries == [JournalEntry(position: revealed.position, cardTitle: title, drawnAt: Self.now)])
    #expect(model.saveStatus == .saved)
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(!model.isDrawing)
  }

  @Test
  func `the injected generator chooses the card from the whole deck`() async {
    let model = makeModel(journal: InMemoryJournalStore())
    var drawn: [String] = []
    for _ in 0 ..< 5 {
      await model.draw()
      drawn.append(model.revealed?.position.rawValue ?? "none")
    }
    #expect(drawn == Self.seedSevenDraws)
  }

  @Test
  func `a card shows its title, or its numeral when the deck prints no title`() async throws {
    let deck = try await FixtureDeckSource.deck("fixture-deck")
    let strength = try #require(CardPosition(rawValue: "major.08"))
    let death = try #require(CardPosition(rawValue: "major.13"))
    #expect(DrawModel.title(of: deck.card(strength)) == "La Force")
    #expect(DrawModel.title(of: deck.card(death)) == "XIII")
  }

  @Test
  func `when the journal cannot save the card stays revealed and is marked not saved`() async throws {
    let model = makeModel(journal: FailingJournalStore())
    await model.draw()
    let revealed = try #require(model.revealed)
    #expect(revealed.position.rawValue == Self.seedSevenDraws[0])
    #expect(model.saveStatus == .notSaved)
    #expect(!model.isDrawing)
  }

  @Test
  func `a second request while a draw is in progress is ignored`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    model.requestDraw()
    model.requestDraw()
    #expect(model.isDrawing)
    await model.completeRequestedDraw()
    await model.completeRequestedDraw()
    #expect(try await journal.entries().count == 1)
  }

  @Test
  func `completing with no request draws nothing`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    await model.completeRequestedDraw()
    #expect(model.revealed == nil)
    #expect(try await journal.entries().isEmpty)
  }

  @Test
  func `the draw view lays out every state of its model`() async {
    let unsaved = makeModel(journal: FailingJournalStore())
    _ = DrawView(model: unsaved).body
    await unsaved.draw()
    _ = DrawView(model: unsaved).body
    let saved = makeModel(journal: InMemoryJournalStore())
    await saved.draw()
    _ = DrawView(model: saved).body
    let failed = makeFailingModel(journal: InMemoryJournalStore())
    await failed.loadDeck()
    _ = DrawView(model: failed).body
    #expect(unsaved.saveStatus == .notSaved)
    #expect(saved.saveStatus == .saved)
    #expect(failed.deckStatus == .failed)
  }

  // MARK: Private

  /// What seed 7 draws from the 78-card fixture pack, five times in a row.
  private static let seedSevenDraws = ["wands.09", "major.01", "pentacles.07", "cups.10", "wands.14"]

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private func makeModel(journal: any JournalStore) -> DrawModel {
    DrawModel(
      deck: { try await FixtureDeckSource.deck("fixture-deck") },
      journal: journal,
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
  }

  private func makeFailingModel(journal: any JournalStore) -> DrawModel {
    DrawModel(
      deck: { throw DeckUnavailable() },
      journal: journal,
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
  }
}
