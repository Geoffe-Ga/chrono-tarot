import DeckLibrary
import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawService

/// The one draw-then-save path (docs/SPEC.md 9.2): it draws from the active
/// deck with the injected generator, saves to the journal, and reports a save
/// that failed without losing the card (FR-DRAW-4, FR-DRAW-8).
struct LibraryDrawServiceTests {
  // MARK: Internal

  @Test
  func `seed 7 draws the same five cards it always has, and saves each one`() async throws {
    let journal = InMemoryJournalStore()
    let service = try Self.service(journal: journal)
    var draws: [CardDraw] = []
    for _ in 0 ..< 5 {
      try await draws.append(service.draw())
    }
    #expect(draws.map(\.card.position.rawValue) == Self.seedSevenDraws)
    #expect(draws.allSatisfy { $0.saved && $0.saveError == nil })
    #expect(draws.allSatisfy { $0.deckName == "Fixture Deck" && $0.drawnAt == Self.now })
    let entries = await journal.entries()
    #expect(entries == draws
      .map { JournalEntry(position: $0.card.position, cardTitle: $0.card.name, drawnAt: Self.now) })
  }

  @Test
  func `a draw carries its card's image file and the deck's proportions, for the reveal`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    let service = LibraryDrawService(
      library: library,
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
    ) { Self.now }
    let draw = try await service.draw()
    let deck = try await library.defaultDeck()
    #expect(try await draw.imageURL == library.imageURL(.card, at: draw.card.position, inDeck: deck.manifest.id))
    #expect(draw.imageURL.lastPathComponent == "\(Self.seedSevenDraws[0]).heic")
    #expect(draw.aspectRatio == deck.manifest.aspectRatio)
  }

  @Test
  func `when the journal cannot save, the card is still drawn and the failure comes back with it`() async throws {
    let service = try Self.service(journal: FailingJournalStore())
    let draw = try await service.draw()
    #expect(draw.card.position.rawValue == Self.seedSevenDraws[0])
    #expect(!draw.saved)
    #expect(draw.saveError == .unavailable)
  }

  @Test
  func `a deck that cannot load is a typed error, never a stand-in card, and nothing is saved`() async {
    let journal = InMemoryJournalStore()
    let service = LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource(packs: [])),
      journal: journal,
      generator: SeededGenerator(seed: 7),
    ) { Self.now }
    await #expect(throws: DrawServiceError.deckUnavailable(.noFreeDeck)) {
      try await service.draw()
    }
    await #expect(throws: DrawServiceError.deckUnavailable(.noFreeDeck)) {
      try await service.activeDeck()
    }
    #expect(await journal.entries().isEmpty)
  }

  @Test
  func `the active deck is the library's default deck, read from the source once however often it is asked for`(
  ) async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let service = LibraryDrawService(
      library: DeckLibrary(source: source),
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
    ) { Self.now }
    #expect(try await service.activeDeck().manifest.name == "Fixture Deck")
    _ = try await service.activeDeck()
    _ = try await service.draw()
    #expect(await source.loads == 1)
  }

  // MARK: Private

  /// What seed 7 draws from the 78-card fixture pack, five times in a row.
  /// The tracer's draw (#16) chose these, and the engine must not change them.
  private static let seedSevenDraws = ["wands.09", "major.01", "pentacles.07", "cups.10", "wands.14"]

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private static func service(journal: any JournalStore) throws -> LibraryDrawService {
    try LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: journal,
      generator: SeededGenerator(seed: 7),
    ) { now }
  }
}
