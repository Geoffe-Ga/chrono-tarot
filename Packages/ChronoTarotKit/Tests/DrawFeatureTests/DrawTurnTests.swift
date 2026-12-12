import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// The card's turn, `.revealing`, however it was entered: by the morph's
/// end, or by a draw from a revealed card (re: #133, #137).
@MainActor
struct DrawTurnTests {
  /// The card's turn is entered two ways: by the morph's end, and by a draw
  /// from a revealed card, which has no orb to morph from. Either way a
  /// cancelled wait leaves the card turning over, for the view's next task
  /// to finish, and waits out nothing (re: #133, #137). A cancelled morph is
  /// DrawMorphTests'.
  @Test(arguments: [false, true])
  func `a turn whose task is cancelled leaves the card turning over, after the morph or from a revealed card`(
    fromRevealedCard: Bool,
  ) async throws {
    let turnClock = RecordingClock()
    let model = try DrawModels.fixture(turnClock: turnClock)
    await model.draw()
    if fromRevealedCard {
      await model.finishReveal()
      await model.draw()
    } else {
      // The morph is over, as the view's task finds it when it restarts.
      model.phase = .revealing
    }
    #expect(model.phase == .revealing)
    let before = await turnClock.sleeps
    let revealsBefore = model.revealFeedback
    await withTaskGroup(of: Void.self) { group in
      // As SwiftUI cancels the view's task when Draw disappears mid-turn.
      group.cancelAll()
      group.addTask { await model.finishReveal() }
    }
    #expect(model.phase == .revealing, "the turn resumes when Draw appears again")
    #expect(model.revealFeedback == revealsBefore, "a cancelled turn lands nothing")
    #expect(await turnClock.sleeps == before, "a cancelled wait waits out nothing")
  }

  /// A second activation while a card drawn from a revealed one is turning
  /// over is ignored, as one during the morph is (FR-DRAW-7, re: #137).
  @Test
  func `a draw while a card drawn from a revealed one is turning over is ignored`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.draw()
    await model.finishReveal()
    await model.draw()
    #expect(model.phase == .revealing)
    let turning = model.revealedCard
    let draws = model.drawFeedback
    await model.draw()
    #expect(model.phase == .revealing)
    #expect(model.revealedCard == turning, "the card turning over stays")
    #expect(model.drawFeedback == draws, "no second draw begins")
    #expect(await journal.entries().count == 2, "the second activation saves nothing")
  }
}
