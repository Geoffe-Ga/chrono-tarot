import Foundation
import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// How the Draw model loads its deck after a failure (FR-DRAW-8, #100): a
/// tap never retries, entering Draw again does, and a cancelled load is not
/// a failure.
@MainActor
struct DrawModelDeckLoadingTests {
  // MARK: Internal

  @Test
  func `a deck that failed to load cannot be drawn from, and a tap does not reload it`() async {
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
    #expect(await fetches.count == 1, "a tap is never a silent retry; the Retry control is #31's")
    #expect(model.deckStatus == .failed)
  }

  @Test
  func `entering Draw again reloads a deck that failed, and a success clears the failure`() async {
    let fetches = FetchCounter()
    let model = DrawModel(
      deck: {
        await fetches.increment()
        guard await fetches.count > 1 else {
          throw DeckUnavailable()
        }

        return try await FixtureDeckSource.deck("fixture-deck")
      },
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    // The view's `.task` calls loadDeck() again each time Draw reappears.
    await model.loadDeck()
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(model.canDraw)
    #expect(await fetches.count == 2)
  }

  @Test
  func `a load cancelled while the deck is fetched is not a failure`() async {
    let fetches = FetchCounter()
    let model = DrawModel(
      deck: {
        await fetches.increment()
        // A fetch that honours cancellation: it waits until its task is
        // cancelled, then fails as such a source would.
        while !Task.isCancelled {
          await Task.yield()
        }
        throw DeckUnavailable()
      },
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      now: { Self.now },
    )
    do {
      // Leaving this scope cancels the load, as SwiftUI cancels the view's
      // `.task` when Draw disappears mid-load.
      async let _: Void = model.loadDeck()
      while await fetches.count < 1 {
        await Task.yield()
      }
    }
    #expect(model.deckStatus == .loading, "a cancelled load should leave the deck loading, not failed")
    #expect(model.canDraw)
  }

  // MARK: Private

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)
}
