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
  func `back at the draw control the card is put away`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    model.returnToDrawControl()
    #expect(RevealScreen(model: model).card == nil)
  }
}
