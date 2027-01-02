import SwiftUI
import TarotCore
import Testing
@testable import ReferenceFeature

/// A card's art at the full width of the screen, over its page in Reference.
@MainActor
struct ReferenceArtTests {
  // MARK: Internal

  @Test
  func `the art opens on the page on screen, and closing it leaves the page as it was`() async throws {
    let (model, position) = try await Self.opened()
    model.flip(position)
    let path = model.path
    let recents = model.recents
    let page = try #require(ReferenceView(model: model).detailView(for: position))
    page.isArtOpen = true
    #expect(model.isArtOpen)
    #expect(page.isArtOpen)
    page.isArtOpen = false
    #expect(!model.isArtOpen)
    #expect(model.path == path)
    #expect(model.recents == recents, "opening the art is no view of a card")
    #expect(model.orientation(of: position) == .reversed)
  }

  @Test
  func `art opens only on the page on screen, and only that page closes it`() async throws {
    let (model, position) = try await Self.opened()
    model[isArtOpenOn: .group(.cups)] = true
    #expect(!model.isArtOpen)
    model[isArtOpenOn: .card(position)] = true
    model[isArtOpenOn: .group(.cups)] = false
    #expect(model[isArtOpenOn: .card(position)])
    #expect(!model[isArtOpenOn: .group(.cups)])
  }

  @Test
  func `the art goes with its page, and with its deck`() async throws {
    let (model, position) = try await Self.opened()
    model[isArtOpenOn: .card(position)] = true
    model.path = []
    #expect(!model.isArtOpen)
    model.open(position)
    #expect(!model.isArtOpen, "the card opens without it the next time")
    model[isArtOpenOn: .card(position)] = true
    model.activeDeckChanged()
    #expect(!model.isArtOpen)
  }

  // MARK: Private

  private static func opened() async throws -> (ReferenceModel, CardPosition) {
    let model = try await ReferenceModels.loaded()
    let position = try #require(CardPosition(rawValue: "cups.02"))
    model.open(position)
    return (model, position)
  }
}
