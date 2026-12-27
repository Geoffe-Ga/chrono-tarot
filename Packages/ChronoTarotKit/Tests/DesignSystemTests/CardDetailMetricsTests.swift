import SwiftUI
import Testing
@testable import DesignSystem

/// How large card detail's art is (docs/SPEC.md 6.3, S1): its full fraction
/// of the row where it fits, narrowed to the row's budget, and further while
/// the heading beside it is taller than the budget, never below its minimum.
struct CardDetailMetricsTests {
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

  /// A heading exactly as tall as the budget fits it: the art, 50 wide for
  /// its own height of 100, does not narrow, as it would were "fits" taken
  /// to mean shorter than the budget.
  @Test
  func `a heading exactly as tall as the budget fits, so the art does not narrow for it`() {
    let exact: (Double) -> Double = { _ in 100 }
    #expect(CardDetailMetrics.artWidth(rowWidth: 200, budget: 100, aspectRatio: 0.5, headingHeight: exact) == 50)
  }

  @Test
  func `the row's budget is the page's safe height less the padding, the gap and the first line`() {
    let insets = EdgeInsets(top: 47.5, leading: 0, bottom: 20, trailing: 0)
    #expect(CardDetailMetrics.visibleHeight(197, insets: insets) == 129.5)
    #expect(CardDetailMetrics.rowBudget(visibleHeight: 150, firstLine: 40) == 98)
    #expect(CardDetailMetrics.rowBudget(visibleHeight: 150, firstLine: 60) == 78)
    #expect(CardDetailMetrics.firstMeaningLine == 40, "a meaning's heading and first line at the default size")
  }
}
