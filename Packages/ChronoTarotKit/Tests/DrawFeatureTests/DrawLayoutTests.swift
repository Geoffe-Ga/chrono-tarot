import DesignSystem
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// Draw's first page lays the orb out whole, clear of the page indicator,
/// on every watch watchOS 26 runs on, at the default text size, so from
/// launch one tap on it draws a card (S2, #175).
@MainActor
struct DrawLayoutTests {
  // MARK: Internal

  /// The stage takes the first layout whose words, gap and smallest orb fit
  /// its measured height, as its `ViewThatFits` does. On each screen the
  /// words are measured as Draw sets them, beside the development pack's
  /// name, at the stage's width; the orb must then be no smaller than a tap
  /// target, inside the stage, and above the page indicator, where a tap
  /// would turn the page instead of drawing. The words are drawn in the
  /// test host's fonts: on the watch simulator legs, the watch's.
  @Test(arguments: DrawPage.watchOS26)
  func `on every watch watchOS 26 runs on, the orb lies whole on the page, above the page indicator`(
    page: DrawPage,
  ) throws {
    let words = try Self.wordHeights(width: page.stageWidth, showsNotSaved: false)
    let fit = OrbStageFit.first(fitting: page.stageHeight) { words[$0] ?? .infinity }
    #expect(!fit.scrolls, "\(page.name): the words leave no room for the orb at the default text size")
    let orb = fit.orb(width: page.stageWidth, height: page.stageHeight, words: words[fit] ?? .infinity)
    let top = page.stageTop + orb.top
    let bottom = top + orb.diameter
    // The base the orb stands on, and the sparks it lets off, reach below it.
    let reach = bottom + orb.diameter * 0.1
    #expect(orb.diameter >= Spacing.tapTarget, "\(page.name): orb \(orb.diameter) across, \(fit)")
    #expect(
      abs(orb.diameter - 0.6 * page.stageWidth) < 1e-9,
      "\(page.name): the words leave the orb its whole share of the width: \(orb.diameter)",
    )
    #expect(top >= page.stageTop, "\(page.name): orb top \(top), stage top \(page.stageTop)")
    #expect(bottom <= page.stageBottom, "\(page.name): orb bottom \(bottom), stage foot \(page.stageBottom), \(fit)")
    #expect(reach <= page.indicatorTop, "\(page.name): orb reaches \(reach), page indicator \(page.indicatorTop)")
  }

  /// The gear and the card of the day's control lie level with the clock, in
  /// the strip above the page's safe area, and end above the stage, so they
  /// take nothing from the words and the orb the test above measures (#281).
  @Test(arguments: DrawPage.watchOS26)
  func `the gear and the card of the day's control take no height from the page`(page: DrawPage) {
    let top = ClockRow.top(barHeight: page.barHeight)
    #expect(top >= 0, "\(page.name): on the screen")
    #expect(top + Spacing.tapTarget <= page.stageTop, "\(page.name): \(top)")
  }

  /// The card of the day's control keeps one size on every watch, at every
  /// text size and in every state, so it never reaches the clock beside it.
  /// Text scales on the watch legs only (`Rendered`).
  @Test
  func `the card of the day's control keeps its size, so it never reaches the clock`() throws {
    for status in [DailyStatus.unknown, .invitation, .drawn(.waningCrescent)] {
      let button = DailyCardButton(control: DailyControl(status: status)) {
        // A layout test draws nothing.
      }
      for size in DynamicTypeSize.allCases {
        let drawn = try #require(Rendered.size(of: button.dynamicTypeSize(size)))
        #expect(Double(drawn.height) == Spacing.tapTarget, "\(status), \(size): \(drawn.height)")
        #expect(Double(drawn.width) == ClockRow.wordWidth, "\(status), \(size): \(drawn.width)")
      }
    }
  }

  /// At the default text size the word shows under the symbol, so the control
  /// draws at least as high as the two drawn alone, in the same platform's
  /// fonts; neither is ever cut off. On the Mac host the catalog is compiled
  /// by Xcode 27.2, which CI uses, but not by 26.3: there the word is its
  /// key, too wide to fit, so the symbol stands alone and the test below
  /// holds the word. Text scales on the watch legs only (`Rendered`).
  @Test(arguments: [DailyStatus.invitation, .drawn(.fullMoon)])
  func `the card of the day's control shows its word, and is never cut off`(status: DailyStatus) throws {
    let control = DailyControl(status: status)
    let button = DailyCardButton(control: control) {
      // A layout test draws nothing.
    }
    let usual = try #require(Self.drawn(button, at: .large))
    let symbol = try #require(Self.drawn(Image(systemName: control.symbolName).font(Typography.body), at: .large))
    let word = try #require(Self.drawn(DrawCopy.dailyWord.text.font(Typography.caption), at: .large))
    #expect(symbol.height > 0 && word.height > 0)
    if DrawCopy.dailyWord.string != DrawCopy.dailyWord.rawValue {
      #expect(usual.height >= symbol.height + word.height, "\(usual), of \(symbol) and \(word)")
    }
    for size in DynamicTypeSize.allCases {
      let drawn = try #require(Self.drawn(button, at: size))
      #expect(drawn.minX >= 0 && drawn.maxX <= ClockRow.wordWidth, "\(size): \(drawn)")
      #expect(drawn.minY >= 0 && drawn.maxY <= Spacing.tapTarget, "\(size): \(drawn)")
    }
  }

  /// Read from the source, since the word is drawn only where the catalog is
  /// compiled.
  @Test
  func `the card of the day's control offers its word under the symbol first`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DailyCardButton.swift")
    let fits = try #require(Repository.block(startingWith: "ViewThatFits {", in: lines))
    let word = try #require(fits.firstIndex(of: "DrawCopy.dailyWord.text.font(Typography.caption)"))
    #expect(fits[word - 1] == "symbol" && fits[word - 2] == "VStack(spacing: .zero) {")
  }

  /// The deck's name and what went wrong stay in every layout (FR-DRAW-1,
  /// FR-DRAW-4), and nothing tells the wearer to tap the orb (#281).
  @Test(arguments: OrbStageFit.allCases)
  func `the words are the deck's name and what went wrong, in every layout`(fit: OrbStageFit) throws {
    let name = try #require(Self.wordHeights(width: 150, showsNotSaved: false)[fit])
    #expect(name > 0, "the deck's name stays")
    let line = Text(verbatim: "Development Deck").font(Typography.caption).lineLimit(1).dynamicTypeSize(.large)
    #expect(try name == #require(Rendered.size(of: line)).height, "and stands alone, on one line")
    #expect(try #require(Self.wordHeights(width: 150, showsNotSaved: true)[fit]) > name)
    let unreadable = try Self.wordHeights(width: 150, showsNotSaved: false, showsDailyUnreadable: true)
    #expect(try #require(unreadable[fit]) > name, "so does the card of the day's line")
  }

  /// Where the page scrolls, only the first words show as it opens, so what
  /// went wrong is read before the deck's name (re: #58).
  @Test
  func `what went wrong comes first where the page scrolls, and last elsewhere`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawWords.swift")
    let body = try #require(Repository.block(startingWith: "var body", in: lines))
    let first = try #require(body.firstIndex(of: "if fit.scrolls {"))
    let name = try #require(body.firstIndex(of: "if let deckName {"))
    let last = try #require(body.firstIndex(of: "if !fit.scrolls {"))
    #expect(first < name && name < last)
    #expect(body[first + 1] == "problems" && body[last + 1] == "problems")
  }

  /// Offered less height than its words and Retry need together, as on the
  /// 40 mm watch, the deck-failure screen keeps to that height: the words
  /// scroll and Retry stays below them, on the page, rather than the whole
  /// screen running past its foot with Retry out of reach (#175). Offered
  /// room to spare, it takes only what the words and Retry need.
  @Test
  func `the deck-failure screen keeps Retry on a short page, scrolling the words above it`() throws {
    let view = DeckFailedView(screen: DeckFailedScreen(isRetrying: false), answersDoubleTap: true) {
      // A layout test retries nothing.
    }
    let roomy = try #require(Rendered.size(of: view, width: 150, height: 1000))
    // A whole number of points: `Rendered` measures whole pixels, so a view
    // that keeps to a height between two of them reads as the larger.
    let offered = (roomy.height / 2).rounded(.down)
    let short = try #require(Rendered.size(of: view, width: 150, height: offered))
    #expect(short.height <= offered, "short \(short.height), offered \(offered)")
    #expect(roomy.height < 1000, "with room to spare it takes only what it needs")
  }

  // MARK: Private

  /// The box `view` draws in, within the frame of the card of the day's
  /// control, at the text size `size`.
  private static func drawn(_ view: some View, at size: DynamicTypeSize) -> CGRect? {
    Rendered.drawnBox(of: view.dynamicTypeSize(size), width: ClockRow.wordWidth, height: Spacing.tapTarget)
  }

  /// The words' height in each layout, at `width`.
  private static func wordHeights(
    width: Double,
    showsNotSaved: Bool,
    showsDailyUnreadable: Bool = false,
  ) throws -> [OrbStageFit: Double] {
    var heights: [OrbStageFit: Double] = [:]
    for fit in OrbStageFit.allCases {
      // At the default text size, where S2 is measured, whatever the host's.
      let words = DrawWords(
        deckName: "Development Deck",
        showsNotSaved: showsNotSaved,
        showsDailyUnreadable: showsDailyUnreadable,
        fit: fit,
      )
      .dynamicTypeSize(.large)
      heights[fit] = try #require(Rendered.size(of: words, width: width)).height
    }
    return heights
  }
}
