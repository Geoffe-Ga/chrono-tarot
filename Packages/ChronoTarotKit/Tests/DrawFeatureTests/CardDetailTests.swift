import DeckLibrary
import DrawService
import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// What card detail shows for a drawn card (FR-DRAW-6): the art, the name,
/// the orientation, and the meaning and keywords for that orientation.
@MainActor
struct CardDetailTests {
  // MARK: Internal

  @Test
  func `an upright draw shows the upright meaning and keywords`() async throws {
    let draw = try await Self.draw()
    let detail = CardDetail(draw: draw, orientation: .upright)
    #expect(detail.name == draw.card.name)
    #expect(detail.deckName == "Fixture Deck")
    #expect(detail.orientation == .upright)
    #expect(detail.meaning == draw.card.upright.text)
    #expect(detail.keywords == draw.card.upright.keywords)
    #expect(detail.imageURL == draw.imageURL)
    #expect(detail.aspectRatio == 11.0 / 19.0)
  }

  @Test
  func `a reversed draw shows the reversed meaning and keywords`() async throws {
    let draw = try await Self.draw()
    let detail = CardDetail(draw: draw, orientation: .reversed)
    #expect(detail.orientation == .reversed)
    #expect(detail.meaning == draw.card.reversed.text)
    #expect(detail.keywords == draw.card.reversed.keywords)
    #expect(detail.meaning != draw.card.upright.text)
  }

  @Test
  func `each orientation has its own label`() {
    #expect(CardDetail.copy(for: .upright) == .upright)
    #expect(CardDetail.copy(for: .reversed) == .reversed)
  }

  @Test
  func `the card's VoiceOver label is its name, orientation and deck`() async throws {
    let detail = try await CardDetail(draw: Self.draw(), orientation: .upright)
    // The catalog's English format, given explicitly: the host's bundle
    // holds the catalog uncompiled, where the format would be its key.
    let label = detail.accessibilityLabel(format: "%1$@, %2$@, %3$@")
    #expect(label == "\(detail.name), \(DrawCopy.upright.string), Fixture Deck")
    #expect(detail.accessibilityLabel == detail.accessibilityLabel(format: DrawCopy.cardLabel.string))
    #expect(detail.orientationCopy == .upright)
  }

  @Test
  func `the keywords read as one line`() async throws {
    let detail = try await CardDetail(draw: Self.draw(), orientation: .upright)
    #expect(detail.keywordLine == detail.keywords.joined(separator: " · "))
  }

  @Test
  func `the detail is identified by its card and orientation`() async throws {
    let draw = try await Self.draw()
    let upright = CardDetail(draw: draw, orientation: .upright)
    #expect(DrawDestination.cardDetail(upright).id == .cardDetail(upright))
    #expect(upright != CardDetail(draw: draw, orientation: .reversed))
  }

  // MARK: Private

  /// The first card seed 7 draws from the fixture pack.
  private static func draw() async throws -> CardDraw {
    try await LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
    ) { DrawModels.now }.draw()
  }
}
