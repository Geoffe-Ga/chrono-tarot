import Testing
import TestSupport
@testable import DrawFeature

/// Every view of the Draw area lays out in every phase of the reveal and for
/// every destination, so no layout path is left unbuilt (QE-9).
@MainActor
struct DrawViewTests {
  @Test
  func `the draw view lays out the card turning over, revealed, and put away`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    #expect(model.phase == .revealing)
    _ = DrawView(model: model).body
    await model.finishReveal()
    #expect(model.phase == .revealed)
    _ = DrawView(model: model).body
    model.showInfo()
    _ = DrawView(model: model).body
    model.returnToDrawControl()
    #expect(model.phase == .idle)
    _ = DrawView(model: model).body
  }

  @Test
  func `card detail lays out for every destination`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    let destination = try #require(model.destination)
    let view = DrawView(model: model)
    _ = view.detailSheet(for: destination)
    switch destination {
    case let .cardDetail(detail):
      _ = CardDetailView(detail: detail, done: model.dismissDetail).body
    }
  }
}
