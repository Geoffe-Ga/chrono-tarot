import Journal
import Testing
import TestSupport
@testable import DrawFeature

/// Draw brought to its draw control for a wearer who tapped the widget
/// (FR-SYS-4, docs/adr/0033).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct DrawControlTests {
  @Test
  func `the draw control shows, any card and sheet are put away, and nothing is drawn`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    model.showDrawControl()
    #expect(model.phase == .idle)
    #expect(model.destination == nil)
    #expect(!model.isScrollHintRetired, "the wearer has not swiped")
    #expect(!model.isDrawing)
    #expect(await journal.count() == 1)
  }

  @Test
  func `a draw under way is left to finish, and its card shows`() async throws {
    let service = try await GatedDrawService(deck: FixtureDeckSource.deck("fixture-deck"))
    let model = DrawModels.serving(service)
    async let drawing: Void = model.draw()
    try await waitUntil("the service holds the call") { await service.isHeld }
    let phase = model.phase
    model.showDrawControl()
    #expect(model.phase == phase)
    await service.release()
    await drawing
    model.showDrawControl()
    #expect(model.phase != .idle, "the card is still turning over")
  }
}
