import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Each row shows its card's thumbnail, never the full image (NFR-3), found
/// through one lookup per deck per load, never one per row. A deck that
/// cannot be found gives a placeholder, not a failure (FR-JRN-10).
@MainActor
struct JournalThumbnailTests {
  @Test
  func `a row's art is its card's thumbnail, never the full image, at the deck's aspect ratio`() async throws {
    let entries = JournalModels.entries(3)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()

    let entry = try #require(model.entries.first)
    let thumbnail = try #require(model.thumbnail(for: entry))

    #expect(thumbnail.url.pathComponents.suffix(3) == ["fixture-deck", "thumbs", "\(entry.position.rawValue).heic"])
    #expect(!thumbnail.url.pathComponents.contains("cards"))
    #expect(thumbnail.aspectRatio == 11.0 / 19.0)
  }

  @Test
  func `each deck is looked up once per load, however many rows it has`() async throws {
    let entries = JournalModels.entries(80) + [
      JournalEntry.fixture(
        id: SequentialIDs.id(900),
        drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
        deckID: "gone-deck",
      ),
    ]
    let decks = try CountingDeckLookup(library: JournalModels.library())
    let model = try await JournalModel(
      store: JournalModels.store(holding: entries),
      decks: decks,
      calendar: JournalModels.london(),
    )

    await model.load()
    #expect(await decks.deckRequests == ["fixture-deck": 1, "gone-deck": 1])
    #expect(await decks.imageRequests == ["fixture-deck": 1])

    await model.loadMore()
    #expect(await decks.deckRequests == ["fixture-deck": 1, "gone-deck": 1], "a later page reuses the decks found")

    await model.load()
    #expect(await decks.deckRequests == ["fixture-deck": 2, "gone-deck": 2], "a reload looks each deck up again")
    #expect(await decks.imageURLRequests == 0, "rows never ask for one image at a time")
  }

  /// A load that does not find art reads no deck, keeps the decks already
  /// found, and leaves a deck not yet found to the next load that finds art.
  @Test
  func `a load that does not find art reads no deck and keeps the art already found`() async throws {
    let store = try await JournalModels.store(holding: JournalModels.entries(3))
    let decks = try CountingDeckLookup(library: JournalModels.library())
    let model = try JournalModel(store: store, decks: decks, calendar: JournalModels.london())

    await model.load(findingArt: false)
    #expect(model.entries.count == 3)
    #expect(await decks.deckRequests.isEmpty)
    #expect(model.thumbnail(for: model.entries[0]) == nil)

    await model.load()
    let gone = JournalEntry.fixture(
      id: SequentialIDs.id(900),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
      deckID: "gone-deck",
    )
    try await store.append(gone)
    await model.load(findingArt: false)
    #expect(await decks.deckRequests == ["fixture-deck": 1], "no deck is read, not even the new one")
    #expect(model.thumbnail(for: model.entries[1]) != nil, "the deck already found is kept")
    #expect(model.thumbnail(for: gone) == nil)
  }

  @Test
  func `an entry whose deck cannot be found has no art, and the journal is not reported as failed`() async throws {
    let gone = JournalEntry.fixture(deckID: "gone-deck")
    let model = try await JournalModels.model(JournalModels.store(holding: [gone]))
    await model.load()
    #expect(model.thumbnail(for: gone) == nil)
    #expect(!model.loadFailed)
    #expect(model.entries == [gone])
  }

  @Test
  func `an entry that is not loaded has no art`() throws {
    let model = try JournalModels.model(InMemoryJournalStore())
    #expect(model.thumbnail(for: JournalEntry.fixture()) == nil)
  }
}
