import Testing
import TestSupport
@testable import DrawFeature

/// The gear that opens Settings (SPEC 6.1): offered at the draw control and
/// on the deck-failure screen, reserved while a draw runs, and absent over
/// the card (re: #133).
@MainActor
struct DrawSettingsGearTests {
  @Test
  func `while a draw runs the gear is hidden and ignored, so the reveal cannot shut a sheet just opened`(
  ) async throws {
    let model = try DrawModels.fixture()
    model.requestDraw()
    let gear = DrawScreen(model: model).settingsGear
    #expect(gear == .reserved)
    #expect(!gear.isOffered, "the gear is invisible, untouchable and hidden from VoiceOver")
    model.showSettings()
    #expect(model.destination == nil, "Settings must not open while the draw is in progress")
    await model.completeRequestedDraw()
    #expect(model.phase == .morphing)
  }

  /// The gear's row keeps its height while a draw runs, so the orb under it
  /// stays where it was until it morphs, rather than jumping up the height of
  /// a tap target first (re: #133).
  @Test
  func `the gear's row keeps its place while a draw runs, so the orb does not move before it morphs`() throws {
    let model = try DrawModels.fixture()
    let atRest = DrawScreen(model: model).settingsGear
    model.requestDraw()
    let drawing = DrawScreen(model: model).settingsGear
    #expect(atRest.holdsRow)
    #expect(drawing.holdsRow, "the row is reserved, not removed, while the draw runs")
    #expect(atRest.isOffered)
    #expect(!drawing.isOffered)
  }

  @Test
  func `the gear is offered at the draw control and while the deck has failed, but not over the card`(
  ) async throws {
    let model = try DrawModels.fixture()
    #expect(DrawScreen(model: model).settingsGear == .shown)
    await model.draw()
    let overCard = DrawScreen(model: model).settingsGear
    #expect(overCard == .absent, "the card is shown at full height")
    #expect(!overCard.holdsRow)
    #expect(!overCard.isOffered)
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).settingsGear == .shown)
    let failed = DrawModels.failing()
    await failed.loadDeck()
    #expect(DrawScreen(model: failed).content == .deckFailed(DeckFailedScreen(isRetrying: false)))
    #expect(DrawScreen(model: failed).settingsGear == .shown, "Settings is reachable while the deck has failed")
    failed.showSettings()
    #expect(failed.destination == .settings)
  }
}
