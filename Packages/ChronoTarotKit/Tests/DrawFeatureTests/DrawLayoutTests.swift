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
    #expect(orb.diameter >= Spacing.tapTarget, "\(page.name): orb \(orb.diameter) across, \(fit)")
    #expect(top >= page.stageTop, "\(page.name): orb top \(top), stage top \(page.stageTop)")
    #expect(bottom <= page.stageBottom, "\(page.name): orb bottom \(bottom), stage foot \(page.stageBottom), \(fit)")
    #expect(bottom <= page.indicatorTop, "\(page.name): orb bottom \(bottom), page indicator \(page.indicatorTop)")
  }

  /// The card of the day's control shares the gear's row, in the width the
  /// gear leaves, and is exactly as tall as the gear on every watch, at
  /// every text size and in every state, so it takes nothing from the stage
  /// the test above measures. Text scales on the watch legs only
  /// (`Rendered`).
  @Test(arguments: DrawPage.watchOS26)
  func `the card of the day's control fits the gear's row, so the orb keeps its place`(page: DrawPage) throws {
    let width = page.stageWidth - Spacing.tapTarget - Spacing.small
    for status in [DailyStatus.unknown, .invitation, .drawn(.waningCrescent)] {
      let button = DailyCardButton(control: DailyControl(status: status, isOffered: true)) {
        // A layout test draws nothing.
      }
      for size in DynamicTypeSize.allCases {
        let drawn = try #require(Rendered.size(of: button.dynamicTypeSize(size), width: width))
        #expect(Double(drawn.height) == Spacing.tapTarget, "\(page.name), \(status), \(size): \(drawn.height)")
        #expect(Double(drawn.width) <= width, "\(page.name), \(status), \(size): \(drawn.width)")
      }
    }
  }

  /// The prompt gives way only in the compact layout, and the small gaps
  /// make the tight layout shorter than the fitted one. The deck's name and
  /// the not-saved line stay in every layout (FR-DRAW-1, FR-DRAW-4).
  @Test
  func `the words lose the prompt only when compact, and never the name or the not-saved line`() throws {
    let words = try Self.wordHeights(width: 150, showsNotSaved: false)
    let fitted = try #require(words[.fitted])
    let tight = try #require(words[.tight])
    let compact = try #require(words[.compact])
    #expect(abs(tight - (fitted - (Spacing.medium - Spacing.small))) < 0.5, "one gap, narrowed: \(fitted), \(tight)")
    #expect(compact < tight)
    #expect(compact > 0, "the deck's name stays")
    let notSaved = try Self.wordHeights(width: 150, showsNotSaved: true)
    let compactNotSaved = try #require(notSaved[.compact])
    #expect(compactNotSaved > compact, "the not-saved line stays when the prompt gives way")
    let unreadable = try Self.wordHeights(width: 150, showsNotSaved: false, showsDailyUnreadable: true)
    #expect(try #require(unreadable[.compact]) > compact, "so does the card of the day's line")
  }

  /// Where the page scrolls, only the first words show as it opens, so what
  /// went wrong is read before the deck's name and the prompt (re: #58).
  @Test
  func `what went wrong comes first where the page scrolls, and last elsewhere`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawWords.swift")
    let body = try #require(Repository.block(startingWith: "var body", in: lines))
    let first = try #require(body.firstIndex(of: "if fit.scrolls {"))
    let name = try #require(body.firstIndex(of: "if let deckName {"))
    let prompt = try #require(body.firstIndex(of: "if fit.showsPrompt {"))
    let last = try #require(body.firstIndex(of: "if !fit.scrolls {"))
    #expect(first < name && name < prompt && prompt < last)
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
