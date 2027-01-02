import Testing
@testable import DrawFeature

/// What the Draw area shows in each phase of the reveal: the draw control,
/// the card turning over, or the revealed card with its info button.
@MainActor
struct RevealScreenTests {
  @Test
  func `before a draw there is no reveal on screen`() throws {
    #expect(try RevealScreen(model: DrawModels.fixture()) == nil)
  }

  @Test
  func `while the card turns over it shows without its info button`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    let screen = try #require(RevealScreen(model: model))
    #expect(screen.card == model.revealedCard)
    #expect(!screen.isSettled)
    #expect(!screen.showsInfoButton)
  }

  @Test
  func `once revealed the card is settled and offers its info button`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    let screen = try #require(RevealScreen(model: model))
    #expect(screen.isSettled)
    #expect(screen.showsInfoButton)
  }

  @Test
  func `the card's hint says what a tap does: skip while it turns, detail once revealed`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    #expect(RevealScreen(model: model)?.cardHint == .cardHintSkip)
    await model.finishReveal()
    #expect(RevealScreen(model: model)?.cardHint == .cardHintDetail)
  }

  @Test
  func `the scroll hint shows over a card left lying, until the wearer first swipes one away`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.hint.offer()
    #expect(RevealScreen(model: model)?.showsScrollHint == false, "not while the card turns over")
    await model.finishReveal()
    model.hint.restart()
    #expect(RevealScreen(model: model)?.showsScrollHint == false, "never right after the draw")
    model.hint.offer()
    #expect(RevealScreen(model: model)?.showsScrollHint == true)
    #expect(RevealScreen(model: model)?.nudges == model.hint.nudges, "each offer is a bounce for the view to play")
    model.swipeCard(width: 0, height: -60)
    await model.draw()
    await model.finishReveal()
    model.hint.offer()
    #expect(RevealScreen(model: model)?.showsScrollHint == false, "once learned, the hint is not shown again")
  }

  @Test
  func `back at the draw control the card is put away`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.returnToDrawControl()
    #expect(RevealScreen(model: model) == nil)
  }
}
