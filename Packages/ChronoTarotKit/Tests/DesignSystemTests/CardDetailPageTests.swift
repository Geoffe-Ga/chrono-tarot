import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The one card detail page Draw and Reference share (owner ruling 4 on
/// #27): the art beside the heading, sized so the meaning is on screen as
/// the page opens (S1), and each meaning with its keywords as chips.
@MainActor
struct CardDetailPageTests {
  // MARK: Internal

  @Test(arguments: [false, true])
  func `the page lays out its art, its slots and its meanings, upright or reversed`(isReversed: Bool) throws {
    let art = CardDetailArt(
      imageURL: URL(filePath: "/test/cards/major.00.heic"),
      aspectRatio: Self.aspectRatio,
      isReversed: isReversed,
    )
    let page = CardDetailPage(art: art) {
      Text(verbatim: "Done")
    } heading: {
      Text(verbatim: "The Fool")
    } content: {
      Self.meanings
    }
    #expect(page.face.isReversed == isReversed)
    let topless = CardDetailPage(art: art) {
      Text(verbatim: "The Fool")
    } content: {
      Self.meanings
    }
    let width = Self.verifiedScreen.width
    let drawn = try #require(Rendered.size(of: page, width: width))
    let drawnTopless = try #require(Rendered.size(of: topless, width: width))
    #expect(drawn.height > drawnTopless.height, "the top slot takes room above the art")
  }

  @Test
  func `a meaning's keywords take room below its text`() throws {
    let width = Self.verifiedScreen.width
    let bare = try #require(Rendered.size(
      of: CardMeaning(heading: nil, text: "A meaning.", keywords: []),
      width: width,
    ))
    let keyed = try #require(Rendered.size(
      of: CardMeaning(heading: nil, text: "A meaning.", keywords: ["one", "two"]),
      width: width,
    ))
    #expect(keyed.height > bare.height)
  }

  /// On every screen watchOS 26 runs on, below the navigation bar the S1
  /// UI test measured there, the art leaves room for the first meaning's
  /// heading and first line before the screen's foot, so the meaning is on
  /// screen as detail opens (S1, owner ruling on #36, 2026-12-12). The page
  /// is given the whole height below the bar, as if the screen's foot had no
  /// inset: the most room the art can take, so the meaning's worst case.
  @Test(arguments: WatchScreen.watchOS26)
  func `on every watch watchOS 26 runs on, the art leaves the first meaning's line on screen`(screen: WatchScreen) {
    let budget = CardDetailMetrics.rowBudget(
      visibleHeight: screen.height - screen.bar,
      topHeight: 0,
      firstLine: CardDetailMetrics.firstMeaningLine,
    )
    let width = CardDetailMetrics.artWidth(screenWidth: screen.width, budget: budget, aspectRatio: Self.aspectRatio)
    let meaningTop = screen.bar + Spacing.small + width / Self.aspectRatio + Spacing.medium
    #expect(meaningTop + CardDetailMetrics.firstMeaningLine <= screen.height, "\(screen.name)")
    #expect(width >= CardDetailMetrics.minimumArtWidth, "\(screen.name): the art is still a card")
  }

  @Test
  func `the art takes its full fraction where the screen is tall enough, and shrinks only where it is not`() {
    let full = 208 * CardDetailMetrics.artWidthFraction
    #expect(CardDetailMetrics.artWidth(screenWidth: 208, budget: nil, aspectRatio: 0.5) == full)
    #expect(CardDetailMetrics.artWidth(screenWidth: 208, budget: 1000, aspectRatio: 0.5) == full)
    #expect(CardDetailMetrics.artWidth(screenWidth: 208, budget: 100, aspectRatio: 0.5) == 50)
    #expect(CardDetailMetrics.artWidth(screenWidth: 208, budget: 10, aspectRatio: 0.5) == CardDetailMetrics
      .minimumArtWidth)
    #expect(CardDetailMetrics.artWidthFraction < 0.5, "the art is narrower than the heading beside it")
    #expect(CardDetailMetrics.minimumArtWidth > Spacing.rowThumbnail, "the smallest art is larger than a row's")
  }

  @Test
  func `the art's budget is the page's safe height less the padding, what sits above, the gaps and the first line`() {
    let insets = EdgeInsets(top: 47.5, leading: 0, bottom: 20, trailing: 0)
    #expect(CardDetailMetrics.visibleHeight(197, insets: insets) == 129.5)
    let bare = CardDetailMetrics.rowBudget(visibleHeight: 150, topHeight: 0, firstLine: 40)
    #expect(bare == 150 - Spacing.small - Spacing.medium - 40)
    let topped = CardDetailMetrics.rowBudget(visibleHeight: 150, topHeight: 30, firstLine: 40)
    #expect(topped == bare - 30 - Spacing.medium, "what sits above takes its own height and a gap")
    #expect(CardDetailMetrics.artHeight(inWidth: 100, aspectRatio: 0.5) == 100 * CardDetailMetrics
      .artWidthFraction / 0.5)
  }

  // MARK: Private

  /// The development pack's art, 11 wide by 19 high.
  private static let aspectRatio = 11.0 / 19.0

  /// The screen of the 46 mm Series 11 and 12 the UI tests run on, in points.
  private static let verifiedScreen = CGSize(width: 208, height: 248)

  /// Two meanings, one with keywords and one without, for a page's content.
  @ViewBuilder
  private static var meanings: some View {
    CardMeaning(heading: Text(verbatim: "Upright"), text: "A first step.", keywords: ["beginnings"])
    CardMeaning(heading: nil, text: "A step with no keywords.", keywords: [])
  }
}
