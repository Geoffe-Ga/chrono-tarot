import Testing
import TestSupport
@testable import DrawFeature

/// The count of saved draws, which AppShell reloads the Journal on, so a draw
/// saved after the wearer swiped to the Journal still shows up there
/// (docs/SPEC.md 6.1).
@MainActor
struct DrawSaveCountTests {
  @Test
  func `a saved draw is counted, and a draw that was not saved is not`() async throws {
    let unsaved = try DrawModels.fixture(journal: FailingJournalStore())
    await unsaved.draw()
    #expect(unsaved.saveStatus == .notSaved)
    #expect(unsaved.savedDraws == 0, "a draw the journal did not keep is not a saved draw")
    let saved = try DrawModels.fixture()
    await saved.draw()
    saved.tapCard()
    await saved.draw()
    #expect(saved.savedDraws == 2, "each saved draw counts once")
  }

  /// A draw the journal did not save plays the system's failure haptic as
  /// its not-saved line appears, once per draw; a saved draw never does
  /// (UX-5, FR-DRAW-4, FR-JRN-9).
  @Test
  func `each draw that was not saved plays failure once, and a saved draw plays none`() async throws {
    let unsaved = try DrawModels.fixture(journal: FailingJournalStore())
    await unsaved.draw()
    #expect(unsaved.unsavedDraws == 1)
    unsaved.tapCard()
    await unsaved.draw()
    #expect(unsaved.unsavedDraws == 2)
    let saved = try DrawModels.fixture()
    await saved.draw()
    #expect(saved.unsavedDraws == 0)
  }
}
