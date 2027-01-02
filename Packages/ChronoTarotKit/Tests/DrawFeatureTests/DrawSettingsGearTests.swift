import Testing
@testable import DrawFeature

/// The gear that opens Settings (SPEC 6.1): offered at the draw control and
/// on the deck-failure screen, and neither while a draw runs nor over the
/// card (re: #133, #281).
@MainActor
struct DrawSettingsGearTests {
  @Test
  func `while a draw runs there is no gear, so the reveal cannot shut a sheet just opened`() async throws {
    let model = try DrawModels.fixture()
    model.requestDraw()
    #expect(!DrawScreen(model: model).offersSettings)
    model.showSettings()
    #expect(model.destination == nil, "Settings must not open while the draw is in progress")
    await model.completeRequestedDraw()
    #expect(model.phase == .morphing)
  }

  @Test
  func `the gear is offered at the draw control and while the deck has failed, but not over the card`(
  ) async throws {
    let model = try DrawModels.fixture()
    #expect(DrawScreen(model: model).offersSettings)
    await model.draw()
    #expect(!DrawScreen(model: model).offersSettings, "the card is shown at full height")
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).offersSettings)
    let failed = DrawModels.failing()
    await failed.loadDeck()
    #expect(DrawScreen(model: failed).content == .deckFailed(DeckFailedScreen(isRetrying: false)))
    #expect(DrawScreen(model: failed).offersSettings, "Settings is reachable while the deck has failed")
    failed.showSettings()
    #expect(failed.destination == .settings)
  }
}
