import DeckLibrary
import DesignSystem
import DrawService
import Foundation
import Journal
import Settings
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
    let detail = CardDetail(draw: draw)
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
    let draw = try await Self.draw(.reversed)
    let detail = CardDetail(draw: draw)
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
    let detail = try await CardDetail(draw: Self.draw())
    // The catalog's English format, given explicitly: the host's bundle
    // holds the catalog uncompiled, where the format would be its key.
    let label = detail.accessibilityLabel(format: "%1$@, %2$@, %3$@")
    #expect(label == "\(detail.name), \(DrawCopy.upright.string), Fixture Deck")
    #expect(detail.accessibilityLabel == detail.accessibilityLabel(format: DrawCopy.cardLabel.string))
    #expect(detail.orientationCopy == .upright)
  }

  @Test
  func `the detail is identified by its card and orientation`() async throws {
    let upright = try await CardDetail(draw: Self.draw())
    #expect(DrawDestination.cardDetail(upright).id == .cardDetail(upright))
    #expect(try await upright != CardDetail(draw: Self.draw(.reversed)))
  }

  /// Draw renders the detail page it shares with Reference, so the two
  /// never fork again (owner ruling 4 on #27).
  @Test
  func `card detail renders the page Draw shares with Reference`() throws {
    let source = try String(
      contentsOf: Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/DrawFeature/CardDetailView.swift"),
      encoding: .utf8,
    )
    #expect(source.contains("CardDetailPage(art: art)"))
    #expect(source.contains("CardMeaning("))
    #expect(!source.contains("ScrollView"), "the shared page does the scrolling")
  }

  /// The detail art of a reversed card lies turned a half turn, as the
  /// reveal left it, and an upright card's lies as it is (re: #128).
  @Test
  func `card detail turns a reversed card's art and leaves an upright card's as it is`() async throws {
    let reversed = try await CardDetail(draw: Self.draw(.reversed))
    let upright = try await CardDetail(draw: Self.draw())
    #expect(reversed.isReversed)
    #expect(!upright.isReversed)
    #expect(Self.view(of: reversed).art.isReversed)
    #expect(!Self.view(of: upright).art.isReversed)
    #expect(Self.view(of: reversed).art.imageURL == reversed.imageURL)
    let drawn = try #require(Rendered.size(of: Self.view(of: reversed), width: 208))
    #expect(drawn.height > 0, "the detail page draws for a reversed card")
  }

  // MARK: Private

  /// Card detail for `detail` with `note`, whose actions do nothing.
  private static func view(of detail: CardDetail, note: String? = nil) -> CardDetailView {
    CardDetailView(detail: detail, note: note, editNote: noAction, done: noAction)
  }

  /// What the actions of a detail under test do: nothing, since what they
  /// call is tested on the model.
  private static func noAction() {
    // A test of what detail shows opens and closes nothing.
  }

  /// The first card seed 7 draws from the fixture pack, lying `orientation`.
  private static func draw(_ orientation: Orientation = .upright) async throws -> CardDraw {
    let drawn = try await LibraryDrawService(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")),
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { DrawModels.now },
    ).draw()
    return CardDraw(
      card: drawn.card,
      orientation: orientation,
      deckName: drawn.deckName,
      theme: drawn.theme,
      imageURL: drawn.imageURL,
      aspectRatio: drawn.aspectRatio,
      drawnAt: drawn.drawnAt,
      entryID: drawn.entryID,
      saveError: drawn.saveError,
    )
  }
}
