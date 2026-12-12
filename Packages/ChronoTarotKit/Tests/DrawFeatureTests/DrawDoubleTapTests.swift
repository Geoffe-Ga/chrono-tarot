import DesignSystem
import Testing
import TestSupport
@testable import DrawFeature

/// Double Tap, the watch's primary-action gesture (UX-3, S2): it draws at the
/// draw control and on a revealed card, Retries on the deck-failure screen,
/// and does nothing while a card is on its way or a sheet is up. `DrawView`
/// gives the gesture to whichever control `DrawScreen.doubleTap` names.
@MainActor
struct DrawDoubleTapTests {
  @Test
  func `at the draw control Double Tap draws, before and after the deck loads`() async throws {
    let model = try DrawModels.fixture()
    #expect(DrawScreen(model: model).doubleTap == .draw, "a draw waits for a deck still loading")
    await model.loadDeck()
    #expect(DrawScreen(model: model).doubleTap == .draw)
  }

  @Test
  func `while a draw runs or the card is on its way, Double Tap does nothing`() async throws {
    let model = try DrawModels.fixture()
    model.requestDraw()
    #expect(DrawScreen(model: model).doubleTap == nil, "a draw is in flight (FR-DRAW-7)")
    await model.completeRequestedDraw()
    #expect(model.phase == .morphing)
    #expect(DrawScreen(model: model).doubleTap == nil, "the orb is morphing")
  }

  @Test
  func `on a revealed card Double Tap draws again, and not while its detail or Settings is up`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    #expect(DrawScreen(model: model).doubleTap == .draw, "draw again is the revealed card's primary action")
    model.showInfo()
    #expect(DrawScreen(model: model).doubleTap == nil, "card detail is up")
    model.dismissDetail()
    model.returnToDrawControl()
    model.showSettings()
    #expect(DrawScreen(model: model).doubleTap == nil, "Settings is up")
  }

  @Test
  func `on the deck-failure screen Double Tap retries, and not while a Retry runs`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    #expect(DrawScreen(model: model).doubleTap == .retry)
    model.requestRetry()
    #expect(DrawScreen(model: model).doubleTap == nil, "a Retry is already loading the deck")
  }

  @Test
  func `a draw from a revealed card skips the morph, since no orb is on screen to morph from`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    await model.finishReveal()
    #expect(await clock.sleeps == [Motion.morph, Motion.reveal])

    await model.draw()
    #expect(model.phase == .revealing, "the new card turns over in the old one's place (re: #133)")
    #expect(DrawScreen(model: model).stage == .card, "no outline appears without an orb to become it")
    #expect(model.drawFeedback == 2, "the draw haptic still plays as the new card begins")
    #expect(model.revealFeedback == 1)
    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(model.revealFeedback == 2)
    #expect(
      await clock.sleeps == [Motion.morph, Motion.reveal, Motion.reveal],
      "the second draw waits out the turn alone",
    )
  }

  @Test
  func `a draw after the card was put away morphs from the orb again`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.returnToDrawControl()
    await model.draw()
    #expect(model.phase == .morphing)
  }
}
