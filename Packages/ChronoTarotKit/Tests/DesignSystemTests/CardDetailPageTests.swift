import Foundation
import SwiftUI
import Testing
@testable import DesignSystem

/// The one card detail page Draw and Reference share (owner ruling 4 on
/// #27): the art beside the heading, sized so the meaning is on screen as
/// the page opens (S1), and each meaning with its keywords as chips.
@MainActor
struct CardDetailPageTests {
  // MARK: Internal

  @Test(arguments: [false, true])
  func `the page lays out its art, its slots and its meanings, upright or reversed`(isReversed: Bool) {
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
      CardMeaning(heading: Text(verbatim: "Upright"), text: "A first step.", keywords: ["beginnings"])
      CardMeaning(heading: nil, text: "A step with no keywords.", keywords: [])
    }
    #expect(page.face.isReversed == isReversed)
    _ = page.body
    _ = CardDetailPage(art: art) {
      Text(verbatim: "The Fool")
    } content: {
      Text(verbatim: "A first step.")
    }.body
    _ = CardMeaning(heading: nil, text: "A meaning.", keywords: ["one", "two"]).body
  }

  /// On the 46 mm watch the UI tests run on, 208 by 248 points, the art and
  /// the heading beside it must leave room below the navigation bar for a
  /// meaning's heading and its first line, so the meaning is on screen as
  /// detail opens (S1, assumed default on #36). Smaller watches are not
  /// verified here.
  @Test
  func `on the 46 mm watch the art leaves the meaning's first line on screen`() {
    let width = Self.verifiedScreen.width
    let art = CardDetailMetrics.artHeight(inWidth: width, aspectRatio: Self.aspectRatio)
    let meaningTop = Spacing.small + art + Spacing.medium
    #expect(meaningTop + Self.firstLineOfMeaning <= Self.verifiedScreen.height - Self.navigationBar)
  }

  @Test
  func `the art is narrower than the heading beside it, and no smaller than a row's thumbnail`() {
    #expect(CardDetailMetrics.artWidthFraction < 0.5)
    let width = Self.verifiedScreen.width
    #expect(width * CardDetailMetrics.artWidthFraction > Spacing.rowThumbnail)
    #expect(CardDetailMetrics.artHeight(inWidth: 100, aspectRatio: 0.5) == 100 * CardDetailMetrics
      .artWidthFraction / 0.5)
  }

  // MARK: Private

  /// The development pack's art, 11 wide by 19 high.
  private static let aspectRatio = 11.0 / 19.0

  /// The screen of the 46 mm Series 11 and 12 the UI tests run on, in points.
  private static let verifiedScreen = CGSize(width: 208, height: 248)

  /// The navigation bar over a pushed page, with its back button and title,
  /// as the S1 UI test measured it on the 46 mm simulator.
  private static let navigationBar: Double = 62

  /// A meaning's heading and the first line of its text, at the default
  /// text size.
  private static let firstLineOfMeaning: Double = 40
}
