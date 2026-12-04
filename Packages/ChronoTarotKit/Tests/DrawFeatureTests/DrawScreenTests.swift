import Testing
@testable import DrawFeature

/// The deck line and the state of the Draw button for each state of the
/// model (FR-DRAW-1, FR-DRAW-8). `DrawView` takes both from `DrawScreen`, so
/// checking them checks those parts of the screen without rendering it.
@MainActor
struct DrawScreenTests {
  @Test
  func `while the deck loads there is no deck line, and Draw is enabled`() throws {
    let screen = try DrawScreen(model: DrawModels.fixture())
    #expect(screen.deckLine == nil)
    #expect(screen.isDrawEnabled)
  }

  @Test
  func `a loaded deck shows its name, and Draw is enabled`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    let screen = DrawScreen(model: model)
    #expect(screen.deckLine == .name("Fixture Deck"))
    #expect(screen.deckLine?.accessibilityIdentifier == "draw.deckName")
    #expect(screen.isDrawEnabled)
  }

  @Test
  func `a deck that failed to load shows the failed line, and Draw is disabled`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    let screen = DrawScreen(model: model)
    #expect(screen.deckLine == .failed)
    #expect(screen.deckLine?.accessibilityIdentifier == "draw.deckFailed")
    #expect(!screen.isDrawEnabled)
  }
}
