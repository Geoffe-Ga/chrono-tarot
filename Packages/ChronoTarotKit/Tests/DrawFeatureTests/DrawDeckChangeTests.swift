import DrawService
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// What Draw does when the active deck changes (FR-DECK-2, docs/adr/0030):
/// the draw control follows the new deck, and the card on show does not.
@MainActor
struct DrawDeckChangeTests {
  // MARK: Internal

  @Test
  func `a change of deck restarts the load task, and the draw control shows the new deck`() async throws {
    let service = try await SwitchingDrawService()
    let model = Self.model(over: service)
    await model.loadDeck()
    #expect(DrawScreen(model: model).content == .draw(deckName: "First", showsNotSaved: false))
    await service.use(1)
    let attempt = model.deckLoadAttempt
    model.activeDeckChanged()
    #expect(model.deckLoadAttempt == attempt + 1, "the view's load task is keyed on it")
    await model.loadDeck()
    let screen = DrawScreen(model: model)
    #expect(screen.content == .draw(deckName: "Second", showsNotSaved: false))
    #expect(await screen.gradient == service.gradient(of: 1))
  }

  @Test
  func `the card on show keeps its deck's name and colours until it is put away`() async throws {
    let service = try await SwitchingDrawService()
    let model = Self.model(over: service)
    await model.draw()
    let card = try #require(model.revealedCard)
    let before = DrawScreen(model: model)
    await service.use(1)
    model.activeDeckChanged()
    await model.loadDeck()
    #expect(model.revealedCard == card)
    #expect(DrawScreen(model: model) == before, "nothing about the card on show changes")
    model.returnToDrawControl()
    #expect(DrawScreen(model: model).content == .draw(deckName: "Second", showsNotSaved: false))
    #expect(await DrawScreen(model: model).gradient == service.gradient(of: 1))
    await model.draw()
    #expect(model.revealedCard?.deckName == "Second")
  }

  @Test
  func `a load of the old deck that ends after the change changes nothing`() async throws {
    let service = try await SwitchingDrawService()
    let model = Self.model(over: service)
    await service.holdNext()
    async let stale: Void = model.loadDeck()
    while await !service.isHeld {
      await Task.yield()
    }
    await service.use(1)
    model.activeDeckChanged()
    await model.loadDeck()
    await service.release()
    await stale
    #expect(model.deckStatus == .ready(name: "Second"))
    #expect(await model.theme == service.theme(of: 1))
  }

  @Test
  func `a draw from the old deck that ends after the change shows its card and leaves the new control`() async throws {
    let service = try await SwitchingDrawService()
    let model = Self.model(over: service)
    await service.holdNext()
    async let drawing: Void = model.draw()
    while await !service.isHeld {
      await Task.yield()
    }
    await service.use(1)
    model.activeDeckChanged()
    await model.loadDeck()
    await service.release()
    await drawing
    #expect(model.revealedCard?.deckName == "First")
    #expect(await DrawScreen(model: model).gradient == service.gradient(of: 0))
    #expect(model.deckStatus == .ready(name: "Second"))
    model.returnToDrawControl()
    #expect(await DrawScreen(model: model).gradient == service.gradient(of: 1))
  }

  // MARK: Private

  private static func model(over service: SwitchingDrawService) -> DrawModel {
    DrawModel(
      service: service,
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      announce: AnnouncementLog().record,
    )
  }
}
