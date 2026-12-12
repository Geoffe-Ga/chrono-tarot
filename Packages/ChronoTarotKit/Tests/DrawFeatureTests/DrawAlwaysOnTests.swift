import DesignSystem
import Settings
import Testing
import TestSupport
@testable import DrawFeature

/// Always On (UX-6): when the wrist drops and the screen dims, a reveal under
/// way completes at once, the card stays on show, and the gradient rests
/// (assumed default on #30).
@MainActor
struct DrawAlwaysOnTests {
  @Test
  func `dimming during the morph shows the card face up at once, with the reveal haptic`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    #expect(model.phase == .morphing)

    model.noteAlwaysOn(true)
    #expect(model.phase == .revealed, "a reveal under way completes at once")
    #expect(model.revealFeedback == 1, "the card still lands once")
    await model.finishReveal()
    #expect(await clock.sleeps.isEmpty, "nothing is left to wait out")
    #expect(model.revealFeedback == 1)
  }

  @Test
  func `dimming while the card turns over shows it face up at once`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    // A second draw from the revealed card goes straight to the turn.
    await model.draw()
    #expect(model.phase == .revealing)

    model.noteAlwaysOn(true)
    #expect(model.phase == .revealed)
    #expect(model.revealFeedback == 2)
  }

  @Test
  func `dimming leaves the draw control and a revealed card as they are`() async throws {
    let model = try DrawModels.fixture()
    model.noteAlwaysOn(true)
    #expect(model.phase == .idle, "the draw control stays")
    model.noteAlwaysOn(false)

    await model.draw()
    await model.finishReveal()
    model.noteAlwaysOn(true)
    #expect(model.phase == .revealed, "the last revealed card stays on show")
    #expect(model.revealFeedback == 1, "a card already face up does not land again")
    #expect(RevealScreen(model: model)?.isSettled == true)
  }

  @Test
  func `a draw that comes back while the screen is dim shows its card face up at once`() async throws {
    let clock = RecordingClock()
    let model = try DrawModels.fixture(clock: clock)
    model.requestDraw()
    model.noteAlwaysOn(true)
    await model.completeRequestedDraw()
    #expect(model.phase == .revealed, "no morph and no turn run on a dim screen")
    #expect(model.revealFeedback == 1)
    #expect(model.drawFeedback == 0, "like quick reveal, it plays the one reveal haptic")
    await model.finishReveal()
    #expect(await clock.sleeps.isEmpty)
  }

  @Test
  func `once the screen brightens, the next draw morphs and turns over again`() async throws {
    let model = try DrawModels.fixture()
    model.noteAlwaysOn(true)
    model.noteAlwaysOn(false)
    await model.draw()
    #expect(model.phase == .morphing)
    #expect(model.drawFeedback == 1)
  }

  @Test
  func `the gradient drifts behind the orb, and rests while the screen is dim`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    #expect(DrawScreen(model: model).isGradientDrifting)
    model.noteAlwaysOn(true)
    #expect(!DrawScreen(model: model).isGradientDrifting, "the gradient freezes in Always On (UX-6)")
    #expect(DrawScreen(model: model).stage == .orb, "the orb stays, at rest")
    model.noteAlwaysOn(false)
    #expect(DrawScreen(model: model).isGradientDrifting)
  }
}
