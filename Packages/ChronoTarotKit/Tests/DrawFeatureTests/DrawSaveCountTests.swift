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
}
