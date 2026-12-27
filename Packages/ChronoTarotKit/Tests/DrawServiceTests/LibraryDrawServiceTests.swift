import DeckLibrary
import Foundation
import Journal
import Settings
import Synchronization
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
    let expected = draws.enumerated().map { index, draw in
      JournalEntry(
        id: SequentialIDs.id(UInt64(index + 1)),
        position: draw.card.position,
        orientation: .upright,
        drawnAt: Self.now,
        timeZoneID: "GMT",
        deckID: "fixture-deck",
        deckName: "Fixture Deck",
        cardTitle: draw.card.name,
        meaning: draw.card.upright.text,
        kind: .ordinary,
        note: nil,
      )
    }
    #expect(entries == expected)
    #expect(draws.map(\.entryID) == entries.map(\.id), "each draw names the entry it was saved as")
    #expect(draws.allSatisfy { $0.orientation == .upright }, "reversals are off by default (FR-SET-1)")
  }

  @Test
  func `a draw carries the deck's theme, so Draw is tinted even when the draw loaded the deck`() async throws {
    let draw = try await Self.service(journal: InMemoryJournalStore()).draw()
    let theme = try await FixtureDeckSource.deck("fixture-deck").manifest.theme
    #expect(draw.theme == theme)
  }

  @Test
  func `a draw carries its card's image file and the deck's proportions, for the reveal`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    let service = LibraryDrawService(
      library: library,
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Self.now },
    )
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
    #expect(draw.entryID == nil, "a draw that was not saved names no entry")
  }

  @Test
  func `a deck that cannot load is a typed error, never a stand-in card, and nothing is saved`() async {
    let journal = InMemoryJournalStore()
    let service = LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource(packs: [])),
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Self.now },
    )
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
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Self.now },
    )
    #expect(try await service.activeDeck().manifest.name == "Fixture Deck")
    _ = try await service.activeDeck()
    _ = try await service.draw()
    #expect(await source.loads == 1)
  }

  @Test
  func `with reversals on, seed 7 draws known cards lying known ways, and saves each the way it was drawn`(
  ) async throws {
    let journal = InMemoryJournalStore()
    let service = try Self.service(journal: journal, settings: InMemorySettingsStore(on: [.reversals]))
    var draws: [CardDraw] = []
    for _ in 0 ..< 5 {
      try await draws.append(service.draw())
    }
    #expect(draws.map(\.card.position.rawValue) == Self.seedSevenReversible.map(\.position))
    #expect(draws.map(\.orientation) == Self.seedSevenReversible.map(\.orientation))
    let entries = await journal.entries()
    #expect(entries.map(\.orientation) == draws.map(\.orientation))
    #expect(entries.map(\.position) == draws.map(\.card.position))
    // The meaning kept is the one the way up the card was drawn (FR-JRN-10).
    #expect(entries.map(\.meaning) == draws.map { $0.card.meaning($0.orientation).text })
    #expect(entries[1].meaning == draws[1].card.reversed.text)
    #expect(entries[1].meaning != draws[1].card.upright.text)
  }

  /// The zone is read on every draw, so a draw made after travel records
  /// the zone it was made in (docs/SPEC.md 8.6).
  @Test
  func `each entry records the zone it was drawn in, read at the time of the draw`() async throws {
    let auckland = try #require(TimeZone(identifier: "Pacific/Auckland"))
    let london = try #require(TimeZone(identifier: "Europe/London"))
    let zone = Mutex(auckland)
    let journal = InMemoryJournalStore()
    let service = try LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { zone.withLock { $0 } },
      now: { Self.now },
    )
    _ = try await service.draw()
    zone.withLock { $0 = london }
    _ = try await service.draw()
    let entries = await journal.entries()
    #expect(entries.map(\.timeZoneID) == ["Pacific/Auckland", "Europe/London"])
    #expect(entries.allSatisfy { $0.kind == .ordinary && $0.note == nil }, "a draw is ordinary and has no note")
    #expect(entries.allSatisfy { $0.deckID == "fixture-deck" && $0.deckName == "Fixture Deck" })
  }

  @Test
  func `reversals are read on every draw, so turning them off makes the next draw upright with no relaunch`(
  ) async throws {
    let settings = InMemorySettingsStore(on: [.reversals])
    let service = try Self.service(journal: InMemoryJournalStore(), settings: settings)
    var orientations: [Orientation] = []
    for _ in 0 ..< 5 {
      try await orientations.append(service.draw().orientation)
    }
    #expect(orientations.contains(.reversed), "seed 7 should turn up a reversed card within five draws")
    await settings.set(.reversals, to: false)
    for _ in 0 ..< 20 {
      #expect(try await service.draw().orientation == .upright)
    }
  }

  @Test
  func `two draws of the same card at the same instant are two journal entries`() async throws {
    let journal = InMemoryJournalStore()
    let service = try LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: journal,
      generator: SameCardGenerator(),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Self.now },
    )
    let first = try await service.draw()
    let second = try await service.draw()
    #expect(first.card.position == second.card.position, "the generator turns up one card every time")
    let entries = await journal.entries()
    #expect(entries.count == 2)
    #expect(entries[0] != entries[1], "two draws are two entries, even of the same card at the same instant")
  }

  // MARK: Private

  /// What seed 7 draws with reversals on. Each orientation takes the one
  /// value after its card's (RNG-3), so the cards are every other card of
  /// the upright-only sequence: the 1st, 3rd and 5th of `seedSevenDraws`,
  /// then two more.
  private static let seedSevenReversible: [(position: String, orientation: Orientation)] = [
    ("wands.09", .upright),
    ("pentacles.07", .reversed),
    ("wands.14", .reversed),
    ("cups.01", .reversed),
    ("major.10", .upright),
  ]

  /// What seed 7 draws from the 78-card fixture pack, five times in a row.
  /// The tracer's draw (#16) chose these, and the engine must not change them.
  private static let seedSevenDraws = ["wands.09", "major.01", "pentacles.07", "cups.10", "wands.14"]

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private static func service(
    journal: any JournalStore,
    settings: any SettingsStore = InMemorySettingsStore(),
  ) throws -> LibraryDrawService {
    try LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: settings,
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { now },
    )
  }
}
