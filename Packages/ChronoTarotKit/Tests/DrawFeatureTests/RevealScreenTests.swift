import Foundation
import Testing
import TestSupport
@testable import DrawFeature

/// What the Draw area shows in each phase of the reveal: the draw control,
/// the card turning over, or the revealed card with its info button.
@MainActor
struct RevealScreenTests {
  @Test
  func `before a draw the draw control shows and there is no card`() throws {
    let screen = try RevealScreen(model: DrawModels.fixture())
    #expect(screen.card == nil)
    #expect(!screen.isSettled)
    #expect(!screen.showsInfoButton)
    #expect(!screen.showsNotSaved)
  }

  @Test
  func `while the card turns over it shows without its info button`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    let screen = RevealScreen(model: model)
    #expect(screen.card == model.revealedCard)
    #expect(screen.card != nil)
    #expect(!screen.isSettled)
    #expect(!screen.showsInfoButton)
    #expect(!screen.showsNotSaved)
  }

  @Test
  func `once revealed the card is settled and offers its info button`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    let screen = RevealScreen(model: model)
    #expect(screen.card != nil)
    #expect(screen.isSettled)
    #expect(screen.showsInfoButton)
  }

  @Test
  func `a card that was not saved says so over the card`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    #expect(RevealScreen(model: model).showsNotSaved)
    model.returnToDrawControl()
    #expect(!RevealScreen(model: model).showsNotSaved, "the draw control shows the not-saved line itself")
  }

  @Test
  func `the card's hint says what a tap does: skip while it turns, detail once revealed`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    #expect(RevealScreen(model: model).cardHint.key == "Shows the card now")
    await model.finishReveal()
    #expect(RevealScreen(model: model).cardHint.key == "Opens card detail")
  }

  @Test
  func `the swipe hint shows on revealed cards until the wearer first swipes back`() async throws {
    let model = try DrawModels.fixture()
    #expect(!RevealScreen(model: model).showsSwipeHint)
    await model.draw()
    #expect(!RevealScreen(model: model).showsSwipeHint, "not while the card turns over")
    await model.finishReveal()
    #expect(RevealScreen(model: model).showsSwipeHint)
    model.swipeCard(width: 0, height: -60)
    await model.draw()
    await model.finishReveal()
    #expect(!RevealScreen(model: model).showsSwipeHint, "once learned, the hint is not shown again")
  }

  @Test
  func `back at the draw control the card is put away`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.returnToDrawControl()
    #expect(RevealScreen(model: model).card == nil)
  }
}
