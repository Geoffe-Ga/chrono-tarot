import DeckLibrary
import DesignSystem
import DrawService
import Foundation
import Journal
import Settings
import SwiftUI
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
    // The catalog's English format, given explicitly: Xcode 26.3
    // leaves the catalog uncompiled on the Mac, where the format would be its
    // key.
    let label = detail.accessibilityLabel(format: "%1$@, %2$@, %3$@")
    #expect(label == "\(detail.name), \(DrawCopy.upright.string), Fixture Deck")
    #expect(detail.accessibilityLabel == detail.accessibilityLabel(format: DrawCopy.cardLabel.string))
    #expect(detail.orientationCopy == .upright)
  }

  /// FR-DAY-4: a card of the day shows its stamp and says it, and an
  /// ordinary draw carries none.
  @Test
  func `a card of the day carries its moon phase, shown in detail and read in its label`() async throws {
    let draw = try await Self.draw()
    let ordinary = CardDetail(draw: draw)
    let daily = CardDetail(daily: DailyCard(draw: draw, moonPhase: .waxingGibbous))
    #expect(ordinary.stamp == nil)
    #expect(daily.stamp == .waxingGibbous)
    let label = daily.accessibilityLabel(format: "%1$@, %2$@, %3$@, card of the day, %4$@")
    #expect(label == "\(daily.name), \(DrawCopy.upright.string), Fixture Deck, card of the day, "
      + DrawCopy.waxingGibbous.string)
    #expect(daily.accessibilityLabel == daily.accessibilityLabel(format: DrawCopy.dailyCardLabel.string))
    #expect(daily.keywords == ordinary.keywords)
    #expect(daily.imageURL == ordinary.imageURL)
    #expect(daily.aspectRatio == ordinary.aspectRatio)
    #expect(Self.view(of: daily).stamp != nil)
    #expect(Self.view(of: ordinary).stamp == nil)
  }

  /// SPEC 8.5: an untitled card shows its numeral, and VoiceOver reads its
  /// position's name, in the reveal's label and in detail's heading (#153).
  @Test
  func `an untitled card shows its numeral and reads to VoiceOver as its position's name`() async throws {
    let detail = try await CardDetail(draw: Self.draw(of: "major.13"))
    #expect(detail.name == "XIII")
    #expect(detail.spokenName == "Title major.13")
    let label = detail.accessibilityLabel(format: "%1$@, %2$@, %3$@")
    #expect(label == "Title major.13, \(DrawCopy.upright.string), Fixture Deck")
    #expect(!detail.accessibilityLabel.contains("XIII"))
  }

  @Test
  func `a titled card reads to VoiceOver as the title it shows`() async throws {
    let detail = try await CardDetail(draw: Self.draw(of: "major.08"))
    #expect(detail.name == "La Force")
    #expect(detail.spokenName == "La Force")
  }

  /// The reveal reads the card's label, and detail's heading shows the name
  /// and reads the spoken one (#153).
  @Test
  func `the reveal and detail's heading read the spoken name to VoiceOver`() throws {
    let detail = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/CardDetailView.swift")
    let heading = ("Text(verbatim: detail.name)", ".accessibilityLabel(Text(verbatim: detail.spokenName))")
    #expect(zip(detail, detail.dropFirst()).contains { $0 == heading }, "the heading must read the spoken name")
    let draw = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/RevealedCardView.swift")
    #expect(draw.contains(".accessibilityLabel(Text(verbatim: reveal.card.accessibilityLabel))"))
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
    #expect(source.contains("CardDetailPage(art: art, enlargement: enlargement)"))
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

  /// NFR-8: the system hides what is marked private in Always On, and the app
  /// hides the note once it is left (re: #199). Either way the note draws
  /// differently.
  @Test
  func `the note is hidden in Always On and once the app is left`() async throws {
    let note = try await Self.view(of: CardDetail(draw: Self.draw())).noteText("A private thought.")
    #expect(try Self.pixels(note.redacted(reason: .privacy)) != Self.pixels(note))
    #expect(try Self.pixels(note, in: .background) != Self.pixels(note))
  }

  // MARK: Private

  /// The pixels `view` draws at the 40 mm watch's width while the app is in
  /// `phase`.
  private static func pixels(_ view: some View, in phase: ScenePhase = .active) throws -> Data {
    let renderer = ImageRenderer(content: view.frame(width: 162).environment(\.scenePhase, phase))
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }

  /// Card detail for `detail` with `note`, whose actions do nothing.
  private static func view(of detail: CardDetail, note: String? = nil) -> CardDetailView {
    CardDetailView(detail: detail, note: note, isArtOpen: .constant(false), editNote: noAction, done: noAction)
  }

  /// What the actions of a detail under test do: nothing, since what they
  /// call is tested on the model.
  private static func noAction() {
    // A test of what detail shows opens and closes nothing.
  }

  /// The fixture pack's card at `raw`, drawn upright and saved.
  private static func draw(of raw: String) async throws -> CardDraw {
    let deck = try await FixtureDeckSource.deck("fixture-deck")
    return try CardDraw(
      card: deck.card(#require(CardPosition(rawValue: raw))),
      orientation: .upright,
      deckName: deck.manifest.name,
      theme: deck.manifest.theme,
      imageURL: URL(filePath: "/cards/\(raw).heic"),
      aspectRatio: deck.manifest.aspectRatio,
      drawnAt: DrawModels.now,
      entryID: SequentialIDs.id(1),
      saveError: nil,
    )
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
