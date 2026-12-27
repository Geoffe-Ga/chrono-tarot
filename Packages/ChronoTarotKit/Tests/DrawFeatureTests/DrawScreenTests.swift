import Testing
import TestSupport
@testable import DrawFeature

/// What the Draw area shows for each state of the model (FR-DRAW-1,
/// FR-DRAW-4, FR-DRAW-8). `DrawView` takes it from `DrawScreen`, so checking
/// the mapping checks the screen without rendering it.
@MainActor
struct DrawScreenTests {
  // MARK: Internal

  @Test
  func `while the deck loads there is no deck name and no notice`() throws {
    let screen = try DrawScreen(model: DrawModels.fixture())
    #expect(screen.content == .draw(deckName: nil, showsNotSaved: false))
  }

  @Test
  func `a loaded deck shows its name`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    #expect(DrawScreen(model: model).content == .draw(deckName: "Fixture Deck", showsNotSaved: false))
  }

  @Test
  func `a deck that failed to load shows the failure screen with Retry enabled`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    #expect(DrawScreen(model: model).content == .deckFailed(DeckFailedScreen(isRetrying: false)))
  }

  @Test
  func `while a Retry runs the failure screen shows it is working`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    model.requestRetry()
    #expect(DrawScreen(model: model).content == .deckFailed(DeckFailedScreen(isRetrying: true)))
  }

  /// The screen model, not the view, decides Retry's title (#117), and
  /// Double Tap reads the same state, so the two cannot disagree.
  @Test
  func `the failure screen titles Retry from its state, and Double Tap reads the same state`() async throws {
    let model = DrawModels.failing()
    await model.loadDeck()
    let idle = DrawScreen(model: model)
    let idleFailure = try #require(Self.failure(on: idle))
    #expect(idleFailure.retryTitle == .retryButton)
    #expect(idle.doubleTap == .retry)
    model.requestRetry()
    let retrying = DrawScreen(model: model)
    let retryingFailure = try #require(Self.failure(on: retrying))
    #expect(retryingFailure.retryTitle == .retryingButton, "Retry should say it is working while it runs")
    #expect(retrying.doubleTap == nil, "Double Tap should not retry while a Retry runs")
  }

  @Test
  func `a card that was not saved shows the notice over the card, then under the draw control`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    let reveal = try #require(RevealScreen(model: model))
    #expect(DrawScreen(model: model).content == .reveal(reveal, showsNotSaved: true))
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).content == .draw(deckName: "Fixture Deck", showsNotSaved: true))
  }

  @Test
  func `a card that was saved shows no notice on either screen`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    let reveal = try #require(RevealScreen(model: model))
    #expect(DrawScreen(model: model).content == .reveal(reveal, showsNotSaved: false))
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).content == .draw(deckName: "Fixture Deck", showsNotSaved: false))
  }

  // MARK: Private

  /// The failure screen `screen` shows, or `nil` when it shows another.
  private static func failure(on screen: DrawScreen) -> DeckFailedScreen? {
    if case let .deckFailed(failed) = screen.content {
      return failed
    }
    return nil
  }
}
