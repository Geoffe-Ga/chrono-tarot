import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// The drawn card's art at the full width of the screen, over its detail.
@MainActor
struct DrawArtTests {
  @Test
  func `the art opens over detail, and closes with it`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    let detail = model.destination
    model.isArtOpen = true
    model.isArtOpen = false
    #expect(model.destination == detail, "closing the art returns to detail as it was")
    model.isArtOpen = true
    model.dismissDetail()
    #expect(!model.isArtOpen)
    model.showInfo()
    #expect(!model.isArtOpen, "detail opens without it the next time")
  }

  @Test
  func `detail's art reads and writes the model, and is read as the revealed card is`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    let card = try #require(model.revealedCard)
    let binding = Bindable(model).isArtOpen
    let view = CardDetailView(detail: card, note: nil, isArtOpen: binding, editNote: nil, done: model.dismissDetail)
    #expect(!view.isArtOpen)
    view.isArtOpen = true
    #expect(model.isArtOpen)
    let source = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/CardDetailView.swift")
    #expect(source.contains("cardLabel: detail.accessibilityLabel,"))
    let draw = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")
    #expect(draw.contains("isArtOpen: $model.isArtOpen,"))
  }
}
