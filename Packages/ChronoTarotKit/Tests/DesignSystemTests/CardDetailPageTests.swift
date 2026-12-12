import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

// MARK: - CardDetailPageTests

/// The one card detail page Draw and Reference share (owner ruling 4 on
/// #27): the art beside the heading, sized so the meaning is on screen as
/// the page opens on every watch watchOS 26 runs on (S1, owner ruling on
/// #36, 2026-12-12), and each meaning with its keywords as chips.
@MainActor
struct CardDetailPageTests {
  // MARK: Internal

  @Test(arguments: [false, true])
  func `the page lays out its art, its heading and its meanings, upright or reversed`(isReversed: Bool) throws {
    let page = CardDetailPage(art: Self.art(isReversed: isReversed)) {
      Text(verbatim: "The Fool")
    } content: {
      Self.meanings
    }
    #expect(page.face.isReversed == isReversed)
    let drawn = try #require(Rendered.size(of: page, width: 208))
    #expect(drawn.height > 0)
  }

  @Test
  func `a meaning's keywords take room below its text`() throws {
    let bare = try #require(Rendered.size(of: CardMeaning(heading: nil, text: "A meaning.", keywords: []), width: 208))
    let keyed = try #require(Rendered.size(
      of: CardMeaning(heading: nil, text: "A meaning.", keywords: ["one", "two"]),
      width: 208,
    ))
    #expect(keyed.height > bare.height)
  }

  /// The page sizes its art from the safe height it measured. Here it is
  /// given that height, 142 points, as if measured: 142 less the top
  /// padding (4), the gap below the row (8) and the first meaning's line
  /// (40) leaves the row 90 points. In a 208-point page the row is 200
  /// wide, where the art at its full 0.36 would be 72 wide and 124.36 high
  /// (11 by 19). So the art narrows to 90 high, and the page is 34.36
  /// points shorter than one with room to spare.
  @Test
  func `the page narrows the art to the row's budget from its measured height`() throws {
    let roomy = try #require(Rendered.size(of: Self.page(visibleHeight: 1000), width: 208))
    let short = try #require(Rendered.size(of: Self.page(visibleHeight: 142), width: 208))
    #expect(abs((roomy.height - short.height) - 34.36) < 0.5, "roomy \(roomy.height), short \(short.height)")
    let unmeasured = try #require(Rendered.size(of: Self.page(visibleHeight: nil), width: 208))
    #expect(unmeasured.height == roomy.height, "until it is measured, the art takes its full fraction")
  }

  /// A larger text size keeps more room for the first line: given 50
  /// instead of 40 at the same measured height, the row's budget is 80
  /// rather than 90, so the art, already narrowed to the budget and still
  /// above its minimum (80 × 11 / 19 = 46.3 wide), is 10 shorter.
  @Test
  func `the column keeps the first line's room at the text size it is given`() throws {
    let base = try #require(Rendered.size(of: Self.page(visibleHeight: 142), width: 208))
    let larger = try #require(Rendered.size(of: Self.page(visibleHeight: 142, firstLine: 50), width: 208))
    #expect(abs((base.height - larger.height) - 10) < 0.5, "base \(base.height), larger \(larger.height)")
  }

  /// The row lays out two views, the art and the heading. A heading of two
  /// views, or of none, is still one view beside the art, and the art, 90
  /// high at this height, sets the row as it does beside one letter. Were
  /// the heading's views laid out as the row's own, the row would draw
  /// nothing and the column would be shorter.
  @Test
  func `a heading of several views, or of none, still sits beside the art`() throws {
    let single = try #require(Rendered.size(of: Self.page(visibleHeight: 142), width: 208))
    let pair = try #require(Rendered.size(
      of: Self.column {
        Text(verbatim: "A")
        Text(verbatim: "B")
      },
      width: 208,
    ))
    let none = try #require(Rendered.size(of: Self.column { EmptyView() }, width: 208))
    #expect(pair.height == single.height, "two views \(pair.height), one \(single.height)")
    #expect(none.height == single.height, "no view \(none.height), one \(single.height)")
  }

  /// The page hands the column the height it measured and the first line at
  /// the wearer's text size. Drawn off screen, a page's scroll view has a
  /// fixed height and reports no geometry change, so no test can measure
  /// this wiring: it is pinned in the source.
  @Test
  func `the page gives the column its measured height and its scaled first line`() throws {
    let path = "Packages/ChronoTarotKit/Sources/DesignSystem/CardDetailPage.swift"
    let source = try String(contentsOf: Repository.root.appending(path: path), encoding: .utf8)
    #expect(source.contains("visibleHeight: visibleHeight,"))
    #expect(source.contains("firstLine: firstLine,"))
    #expect(source.contains("action: { visibleHeight = $0 }"))
    #expect(source.contains(
      "@ScaledMetric(relativeTo: .body)\n  private var firstLine = CardDetailMetrics.firstMeaningLine",
    ))
  }

  /// On every screen watchOS 26 runs on, the row of the art and the longest
  /// heading the development pack has fits the height the page leaves it
  /// below the navigation bar the S1 UI test measured there. The page is
  /// given the whole height below the bar, down to the screen's edge, and
  /// the meaning's heading and first line must fit above that edge.
  @Test(arguments: WatchScreen.watchOS26)
  func `on every watch watchOS 26 runs on, the row leaves the first meaning's line on screen`(
    screen: WatchScreen,
  ) throws {
    let budget = CardDetailMetrics.rowBudget(
      visibleHeight: screen.height - screen.bar,
      firstLine: CardDetailMetrics.firstMeaningLine,
    )
    for heading in Self.longestHeadings {
      let row = try #require(Rendered.size(of: Self.row(budget: budget, heading: heading), width: screen.rowWidth))
      let meaningTop = screen.bar + Spacing.small + row.height + Spacing.medium
      #expect(meaningTop + CardDetailMetrics.firstMeaningLine <= screen.height, "\(screen.name), row \(row.height)")
    }
  }

  /// A title far longer than any card's, at 40 mm: the art gives the
  /// heading width, down to its minimum, before the heading pushes the
  /// meaning down.
  @Test
  func `beside a very long title the art narrows to give the heading room`() {
    let screen = WatchScreen.watchOS26[0]
    let budget = CardDetailMetrics.rowBudget(
      visibleHeight: screen.height - screen.bar,
      firstLine: CardDetailMetrics.firstMeaningLine,
    )
    let long = CardDetailHeading(details: Self.majorDetails) {
      Text(verbatim: "The Hierophant of the Seven Pentacles and the Wheel of Fortune")
    }
    let short = CardDetailHeading(details: []) { Text(verbatim: "Sun") }
    let artBesideLong = Self.artWidth(rowWidth: screen.rowWidth, budget: budget, heading: long)
    let artBesideShort = Self.artWidth(rowWidth: screen.rowWidth, budget: budget, heading: short)
    #expect(artBesideLong < artBesideShort)
    #expect(artBesideLong >= CardDetailMetrics.minimumArtWidth)
  }

  /// A heading 120 high when narrower than 100 points and 70 when wider, in
  /// a row 154 wide with a budget of 100: the art, 55.44 wide at its full
  /// fraction, narrows a point at a time until the heading is at least 100
  /// wide, at 45.44, where it is 45.44 × 19 / 11 = 78.49 high, taller than
  /// the heading's 70.
  @Test
  func `the row narrows the art until the heading beside it fits`() throws {
    let row = CardDetailRow(budget: 100, aspectRatio: Self.aspectRatio) {
      Color.clear
      StepHeading(narrowerThan: 100, tall: 120, short: 70) { EmptyView() }
    }
    let size = try #require(Rendered.size(of: row, width: 154))
    #expect(abs(size.height - 78.49) < 0.05, "row \(size.height)")
  }

  /// A heading too tall for the budget at any width the art allows: the
  /// art stops at 44 wide (76 high) and the row takes the heading's 120.
  @Test
  func `a heading too tall even beside the narrowest art sets the row's height`() throws {
    let row = CardDetailRow(budget: 100, aspectRatio: Self.aspectRatio) {
      Color.clear
      StepHeading(narrowerThan: 200, tall: 120, short: 70) { EmptyView() }
    }
    let size = try #require(Rendered.size(of: row, width: 154))
    #expect(size.height == 120)
  }

  @Test
  func `the art takes its full fraction where it fits, narrows to the budget, and never below its minimum`() {
    let none: (Double) -> Double = { _ in 0 }
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: nil, aspectRatio: 0.5, headingHeight: none) == 72)
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 1000, aspectRatio: 0.5, headingHeight: none) == 72)
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 100, aspectRatio: 0.5, headingHeight: none) == 50)
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 10, aspectRatio: 0.5, headingHeight: none) == 44)
    #expect(CardDetailMetrics.artWidthFraction < 0.5, "the art is narrower than the heading beside it")
    #expect(CardDetailMetrics.minimumArtWidth > Spacing.rowThumbnail, "the smallest art is larger than a row's")
  }

  /// A heading 120 high when narrower than 145 points and 80 when wider:
  /// beside it the art, 50 wide for its own height, narrows to 47, where the
  /// heading is 200 - 47 - 8 = 145 wide and fits the budget of 100.
  @Test
  func `the art narrows further while the heading beside it is taller than the budget`() {
    let heading: (Double) -> Double = { $0 < 145 ? 120 : 80 }
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 100, aspectRatio: 0.5, headingHeight: heading) == 47)
    let tooTall: (Double) -> Double = { _ in 500 }
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 100, aspectRatio: 0.5, headingHeight: tooTall) == 44)
  }

  @Test
  func `the row's budget is the page's safe height less the padding, the gap and the first line`() {
    let insets = EdgeInsets(top: 47.5, leading: 0, bottom: 20, trailing: 0)
    #expect(CardDetailMetrics.visibleHeight(197, insets: insets) == 129.5)
    #expect(CardDetailMetrics.rowBudget(visibleHeight: 150, firstLine: 40) == 98)
    #expect(CardDetailMetrics.rowBudget(visibleHeight: 150, firstLine: 60) == 78)
    #expect(CardDetailMetrics.firstMeaningLine == 40, "a meaning's heading and first line at the default size")
  }

  // MARK: Private

  /// The development pack's art, 11 wide by 19 high.
  private static let aspectRatio = 11.0 / 19.0

  /// A reversed major's details, the longest detail line the development
  /// pack has.
  private static let majorDetails = [
    CardDetailHeadingDetail(Text(verbatim: "Reversed"), isSpoken: false),
    CardDetailHeadingDetail(Text(verbatim: "XVIII")),
    CardDetailHeadingDetail(Text(verbatim: "Major Arcana")),
  ]

  /// The development pack's longest title, and its longest detail line.
  private static var longestHeadings: [CardDetailHeading<Text>] {
    [
      CardDetailHeading(details: [
        CardDetailHeadingDetail(Text(verbatim: "Reversed"), isSpoken: false),
        CardDetailHeadingDetail(Text(verbatim: "Pentacles")),
      ]) { Text(verbatim: "Placeholder pentacles.14") },
      CardDetailHeading(details: majorDetails) { Text(verbatim: "Placeholder major.18") },
    ]
  }

  /// Two meanings, one with keywords and one without, for a page's content.
  @ViewBuilder
  private static var meanings: some View {
    CardMeaning(heading: Text(verbatim: "Upright"), text: "A first step.", keywords: ["beginnings"])
    CardMeaning(heading: nil, text: "A step with no keywords.", keywords: [])
  }

  private static func art(isReversed: Bool = false) -> CardDetailArt {
    CardDetailArt(
      imageURL: URL(filePath: "/test/cards/major.00.heic"),
      aspectRatio: aspectRatio,
      isReversed: isReversed,
    )
  }

  /// What a page with a one-letter heading scrolls, when its safe height is
  /// `visibleHeight`, with the first line at `firstLine`, by default its
  /// base size of 40. The page scales that to the wearer's text size, which
  /// on the watch simulator is not the base size (it drew 38.14 there), so
  /// the column is given it.
  private static func page(
    visibleHeight: Double?,
    firstLine: Double = CardDetailMetrics.firstMeaningLine,
  ) -> some View {
    CardDetailColumn(
      face: FlippableCardFace(imageURL: art().imageURL, aspectRatio: aspectRatio, isReversed: false),
      aspectRatio: aspectRatio,
      visibleHeight: visibleHeight,
      firstLine: firstLine,
      heading: Text(verbatim: "A"),
      content: Text(verbatim: "A meaning."),
    )
  }

  /// What a page scrolls beside `heading`, at a measured height of 142.
  private static func column(@ViewBuilder heading: () -> some View) -> some View {
    CardDetailColumn(
      face: FlippableCardFace(imageURL: art().imageURL, aspectRatio: aspectRatio, isReversed: false),
      aspectRatio: aspectRatio,
      visibleHeight: 142,
      firstLine: CardDetailMetrics.firstMeaningLine,
      heading: heading(),
      content: Text(verbatim: "A meaning."),
    )
  }

  /// The art beside `heading` in a row with `budget`.
  private static func row(budget: Double, heading: some View) -> some View {
    CardDetailRow(budget: budget, aspectRatio: aspectRatio) {
      FlippableCardFace(imageURL: art().imageURL, aspectRatio: aspectRatio, isReversed: false)
      heading
    }
  }

  /// The art's width the row chooses beside `heading`, from the heading's
  /// drawn height at each width it tries.
  private static func artWidth(rowWidth: Double, budget: Double, heading: some View) -> Double {
    CardDetailMetrics.artWidth(rowWidth: rowWidth, budget: budget, aspectRatio: aspectRatio) { width in
      Rendered.size(of: heading, width: width).map { Double($0.height) } ?? .infinity
    }
  }
}

// MARK: - StepHeading
