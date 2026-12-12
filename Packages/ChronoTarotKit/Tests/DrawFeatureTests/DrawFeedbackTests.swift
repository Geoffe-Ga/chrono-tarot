import Settings
import Testing
import TestSupport
@testable import DrawFeature

/// The draw and reveal haptics (UX-5): the draw haptic as the orb starts to
/// become the card, the reveal haptic as the card lands face up, each once
/// per draw. The model raises a counter for each, which the view plays as a
/// DesignSystem haptic, so a test can count them without a watch.
@MainActor
struct DrawFeedbackTests {
  // MARK: Internal

  @Test
  func `one draw plays the draw haptic once and the reveal haptic once, when the card lands`() async throws {
    let model = try DrawModels.fixture()
    #expect(model.drawFeedback == 0)
    #expect(model.revealFeedback == 0)

    model.requestDraw()
    #expect(model.drawFeedback == 0, "the draw haptic waits for the card the service draws")

    await model.completeRequestedDraw()
    #expect(model.phase == .morphing)
    #expect(model.drawFeedback == 1, "the draw haptic plays as the orb starts to become the card")
    #expect(model.revealFeedback == 0, "the reveal haptic waits for the card to land face up")

    await model.finishReveal()
    #expect(model.phase == .revealed)
    #expect(model.drawFeedback == 1)
    #expect(model.revealFeedback == 1, "the reveal haptic plays as the card lands face up")
  }

  @Test
  func `a second activation while a draw is in flight plays no haptic`() async throws {
    let model = try DrawModels.fixture()
    model.requestDraw()
    model.requestDraw()
    await model.completeRequestedDraw()
    await model.completeRequestedDraw()
    #expect(model.drawFeedback == 1, "an activation during a draw is ignored (FR-DRAW-7)")

    model.requestDraw()
    await model.completeRequestedDraw()
    #expect(model.drawFeedback == 1, "an activation while the orb morphs is ignored too")
    await model.finishReveal()
    #expect(model.revealFeedback == 1)
  }

  @Test
  func `a deck that failed plays no haptic`() async {
    let model = DrawModels.failing()
    await model.loadDeck()
    await model.draw()
    #expect(model.drawFeedback == 0)
    #expect(model.revealFeedback == 0)
  }

  @Test
  func `a draw whose deck fails in the service plays no haptic`() async {
    let model = DrawModels.failing()
    await model.draw()
    #expect(model.deckStatus == .failed)
    #expect(model.drawFeedback == 0)
    #expect(model.revealFeedback == 0)
  }

  @Test
  func `while the morph is waited out the reveal haptic has not played`() async throws {
    let clock = GatedClock()
    let model = try DrawModels.fixture(clock: clock)
    await model.draw()
    async let waiting: Void = model.finishReveal()
    let held = await clockHolds(clock)
    let duringMorph = model.revealFeedback
    await clock.release()
    await waiting
    #expect(held, "the morph should be waited out on the clock")
    #expect(duringMorph == 0, "the reveal haptic must not play before the card lands")
    #expect(model.revealFeedback == 1)
  }

  @Test
  func `a tap that skips the reveal plays the reveal haptic once, and the wait it ends plays no second`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.tapCard()
    #expect(model.revealFeedback == 1, "a skip lands the card at once")
    await model.finishReveal()
    #expect(model.revealFeedback == 1)

    model.tapCard()
    #expect(model.destination != nil, "a tap on the revealed card opens its detail")
    #expect(model.revealFeedback == 1, "opening detail is not a reveal")
  }

  @Test
  func `the same card drawn twice plays both haptics twice`() async throws {
    let model = try await repeatingModel()
    await model.draw()
    await model.finishReveal()
    let first = model.revealedCard
    model.returnToDrawControl()
    await model.draw()
    await model.finishReveal()
    #expect(model.revealedCard == first, "the service draws the same card each time")
    #expect(model.drawFeedback == 2)
    #expect(model.revealFeedback == 2, "a repeated card is still a new reveal (RNG-4)")
  }

  /// A draw again from a revealed card that turns up the same card, the
  /// same way up, changes nothing on screen under quick reveal. The reveal
  /// haptic still plays: it is the only sign that the draw happened, and the
  /// draw was saved (assumed default on #137, see `DrawModel.beginReveal`).
  @Test
  func `with quick reveal, the same card drawn twice plays the reveal haptic twice and the draw haptic never`(
  ) async throws {
    let model = try await repeatingModel(settings: InMemorySettingsStore(on: [.quickReveal]))
    await model.draw()
    #expect(model.phase == .revealed)
    let screen = DrawScreen(model: model)
    await model.draw()
    #expect(model.phase == .revealed)
    #expect(DrawScreen(model: model) == screen, "the same card the same way up: nothing on screen changes")
    #expect(model.drawFeedback == 0, "quick reveal plays one haptic per draw, the reveal's")
    #expect(model.revealFeedback == 2, "the haptic says the unchanged screen is a new draw")
  }

  /// The same holds on a dimmed screen, where a draw shows its card at once
  /// as quick reveal does (UX-6, re: #137).
  @Test
  func `on a dimmed screen, the same card drawn again from a revealed card still plays the reveal haptic`(
  ) async throws {
    let model = try await repeatingModel()
    await model.draw()
    await model.finishReveal()
    model.noteAlwaysOn(true)
    let screen = DrawScreen(model: model)
    await model.draw()
    #expect(model.phase == .revealed)
    #expect(DrawScreen(model: model) == screen, "nothing on screen changes")
    #expect(model.drawFeedback == 1, "only the first draw, on a lit screen, played the draw haptic")
    #expect(model.revealFeedback == 2)
  }

  @Test
  func `a card that could not be saved still plays the reveal haptic once`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    await model.finishReveal()
    #expect(model.saveStatus == .notSaved)
    #expect(model.drawFeedback == 1)
    #expect(model.revealFeedback == 1, "the card is still shown, so it is still revealed (FR-DRAW-4)")
  }

  // MARK: Private

  /// A model whose service draws the deck's first card upright every time.
  private func repeatingModel(settings: any SettingsStore = InMemorySettingsStore()) async throws -> DrawModel {
    let service = try await GatedDrawService(deck: FixtureDeckSource.deck("fixture-deck"))
    await service.release()
    return DrawModel(service: service, settings: settings, clock: ImmediateClock()) { _ in
      // Nothing to announce: every draw is saved.
    }
  }

  /// Whether `clock` comes to hold a wait, polled a bounded number of times
  /// so a model that never waits fails rather than hangs.
  private func clockHolds(_ clock: GatedClock) async -> Bool {
    for _ in 0 ..< 10000 {
      if await clock.isHeld {
        return true
      }
      await Task.yield()
    }
    return await clock.isHeld
  }
}
