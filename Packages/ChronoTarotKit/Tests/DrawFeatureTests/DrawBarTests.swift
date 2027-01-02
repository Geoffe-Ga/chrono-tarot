import DesignSystem
import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// What Draw lays level with the clock, as drawn (docs/SPEC.md 6.1, 15;
/// docs/adr/0043): the gear and the card of the day's control, each only
/// where `DrawScreen` offers it, at one size, and over the page rather than
/// in it.
@MainActor
struct DrawBarTests {
  // MARK: Internal

  /// 99 points together, which end before the clock on the 40 mm watch, and
  /// no more at any text size. Text scales on the watch legs only
  /// (`Rendered`), so there alone a control that grew with it would fail.
  @Test
  func `the gear and the card of the day's control keep one size at every text size`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    let bar = Self.bar(model)
    for size in DynamicTypeSize.allCases {
      let taken = try #require(Rendered.size(of: bar.dynamicTypeSize(size)))
      #expect(taken == CGSize(width: 99, height: 44), "\(size): \(taken)")
      let drawn = try #require(Rendered.drawnBox(of: bar.dynamicTypeSize(size), width: 99, height: 44))
      #expect(CGRect(x: 0, y: 0, width: 99, height: 44).contains(drawn), "\(size): \(drawn)")
      #expect(drawn.minX < 44 && drawn.maxX > 44, "the gear first, then the other: \(drawn)")
    }
  }

  @Test
  func `while the deck has failed the gear stands alone, on a full tap target`() async throws {
    let model = DrawModels.failing()
    await model.loadDeck()
    #expect(try #require(Rendered.size(of: Self.bar(model))) == CGSize(width: 44, height: 44))
    let gear = try #require(Rendered.drawnBox(of: Self.bar(model), width: 44, height: 44))
    #expect(abs(gear.midX - 22) <= 1 && abs(gear.midY - 22) <= 1, "centred in its target: \(gear)")
    let glyph = Image(systemName: "gearshape.fill").font(Typography.cardTitle)
    #expect(gear == Rendered.drawnBox(of: glyph, width: 44, height: 44), "the whole glyph")
  }

  @Test
  func `there is nothing level with the clock while a draw runs, or over the card`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    model.requestDraw()
    #expect(Rendered.size(of: Self.bar(model)) == nil, "a draw runs")
    await model.completeRequestedDraw()
    await model.finishReveal()
    await model.finishReveal()
    try #require(model.phase == .revealed)
    #expect(Rendered.size(of: Self.bar(model)) == nil, "over the card")
    model.returnToDrawControl()
    #expect(Rendered.size(of: Self.bar(model)) != nil)
  }

  /// The gear is drawn in the colour for words on a deck, which reads at
  /// 4.5:1 on the lightest backdrop a deck can have (`DeckContrastTests`).
  /// The middle of its glyph is a hole, so its ring is sampled, three tenths
  /// of the glyph's height below the middle, whatever the platform's font.
  @Test
  func `the gear is drawn in a colour that reads on every deck`() async throws {
    let model = DrawModels.failing()
    await model.loadDeck()
    let gear = try #require(Rendered.drawnBox(of: Self.bar(model), width: 44, height: 44))
    let ring = Self.bar(model).offset(y: 0.3 * gear.height)
    #expect(Rendered.middleColor(of: ring) == Rendered.middleColor(of: Palette.onDeckSecondary))
  }

  /// Draw as a whole: as a draw starts the two controls go, and nothing else
  /// on the page changes or moves, the orb least of all (re: #133). The
  /// page's padding puts them 4 points in.
  @Test
  func `a draw that starts takes the controls off the screen and moves nothing else`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    let atRest = Self.screen(model)
    let controls = try #require(Rendered.drawnBox(of: Self.bar(model), width: 99, height: 44))
    model.requestDraw()
    let changed = try #require(Rendered.difference(
      between: atRest,
      and: Self.screen(model),
      width: Self.width,
      height: Self.height,
    ))
    #expect(abs(changed.minX - controls.minX - 4) <= 1, "both, 4 points in: \(changed), \(controls)")
    #expect(abs(changed.maxX - controls.maxX - 4) <= 1, "both, 4 points in: \(changed), \(controls)")
    #expect(changed.minY >= 0 && changed.maxY <= 44, "nothing below them: \(changed)")
  }

  /// The words Draw hands the stage: what went wrong, under the deck's name.
  @Test
  func `a card that was not saved adds its line under the deck's name`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.loadDeck()
    let before = Self.screen(model)
    await model.draw()
    model.returnToDrawControl()
    try #require(model.saveStatus == .notSaved)
    let changed = try #require(Rendered.difference(
      between: before,
      and: Self.screen(model),
      width: Self.width,
      height: Self.height,
    ))
    let fit = OrbStageFit.fitted
    let name = DrawWords(deckName: "Fixture Deck", showsNotSaved: false, fit: fit)
    let nameHeight = try #require(Rendered.size(of: name, width: Self.width)).height
    let nameFoot = Spacing.small + nameHeight
    #expect(changed.minY >= nameFoot, "the name stays where it is: \(changed), \(nameFoot)")
    #expect(changed.minY < nameFoot + nameHeight, "the line is next, within a line's height: \(changed), \(nameFoot)")
  }

  // MARK: Private

  /// A 46 mm watch's page.
  private static let width = 208.0
  private static let height = 200.0

  /// What Draw lays level with the clock for `model` as it stands.
  private static func bar(_ model: DrawModel) -> DrawBar {
    DrawBar(screen: DrawScreen(model: model), showSettings: model.showSettings, drawDaily: model.requestCardOfTheDay)
  }

  /// Draw for `model` as it stands now: the body is taken at once, so a
  /// later change to the model is not drawn.
  private static func screen(_ model: DrawModel) -> some View {
    DrawView(model: model) { EmptyView() }.body.environment(\.colorScheme, .dark)
  }
}
