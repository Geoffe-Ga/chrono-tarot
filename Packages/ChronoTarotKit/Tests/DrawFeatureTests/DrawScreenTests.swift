import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// The deck line and the state of the Draw button for each state of the
/// model (FR-DRAW-1, FR-DRAW-8). `DrawView` takes both from `DrawScreen`, so
/// checking them checks those parts of the screen without rendering it.
@MainActor
struct DrawScreenTests {
  // MARK: Internal

  @Test
  func `while the deck loads there is no deck line, and Draw is enabled`() {
    let screen = DrawScreen(model: makeModel(deck: { try await FixtureDeckSource.deck("fixture-deck") }))
    #expect(screen.deckLine == nil)
    #expect(screen.isDrawEnabled)
  }

  @Test
  func `a loaded deck shows its name, and Draw is enabled`() async {
    let model = makeModel(deck: { try await FixtureDeckSource.deck("fixture-deck") })
    await model.loadDeck()
    let screen = DrawScreen(model: model)
    #expect(screen.deckLine == .name("Fixture Deck"))
    #expect(screen.deckLine?.accessibilityIdentifier == "draw.deckName")
    #expect(screen.isDrawEnabled)
  }

  @Test
  func `a deck that failed to load shows the failed line, and Draw is disabled`() async {
    let model = makeModel(deck: { throw DeckUnavailable() })
    await model.loadDeck()
    let screen = DrawScreen(model: model)
    #expect(screen.deckLine == .failed)
    #expect(screen.deckLine?.accessibilityIdentifier == "draw.deckFailed")
    #expect(!screen.isDrawEnabled)
  }

  // MARK: Private

  private func makeModel(deck: @escaping @Sendable () async throws -> ResolvedDeck) -> DrawModel {
    DrawModel(
      deck: deck,
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      now: { Date(timeIntervalSince1970: 1_800_000_000) },
    )
  }
}
