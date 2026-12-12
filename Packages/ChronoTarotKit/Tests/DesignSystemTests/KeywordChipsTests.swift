import CoreGraphics
import Foundation
import Testing
import TestSupport
@testable import DesignSystem

/// A meaning's keywords as glass chips that flow onto as many rows as they
/// need (docs/SPEC.md 6.3, DS-1, A11Y-2): which chips share a row, how the
/// chips are finished, and what VoiceOver reads.
@MainActor
struct KeywordChipsTests {
  // MARK: Internal

  @Test(arguments: [
    // No chips, no rows.
    ChipRowsCase(widths: [], width: 100, rows: []),
    // Chips that fit share one row.
    ChipRowsCase(widths: [20, 20, 20], width: 100, rows: [[0, 1, 2]]),
    // Two chips and the gap between them fit exactly: one row.
    ChipRowsCase(widths: [48, 48], width: 100, rows: [[0, 1]]),
    // One point more and the second chip starts a row.
    ChipRowsCase(widths: [48, 49], width: 100, rows: [[0], [1]]),
    // The gap is counted between chips, never before the first.
    ChipRowsCase(widths: [100], width: 100, rows: [[0]]),
    // A chip wider than the row sits on a row of its own, never dropped.
    ChipRowsCase(widths: [30, 150, 30], width: 100, rows: [[0], [1], [2]]),
    // Rows fill in order, each as full as it goes.
    ChipRowsCase(widths: [40, 40, 40, 40, 40], width: 100, rows: [[0, 1], [2, 3], [4]]),
  ])
  func `chips fill each row in order, and wrap when the next will not fit`(row: ChipRowsCase) {
    #expect(ChipFlow.rows(widths: row.widths, width: row.width, spacing: Self.gap) == row.rows)
  }

  @Test
  func `the chips' rows are as tall as their tallest chip, and stack with the gap between`() {
    let sizes = [CGSize(width: 40, height: 10), CGSize(width: 40, height: 14), CGSize(width: 40, height: 12)]
    let size = ChipFlow.size(of: sizes, width: 100, spacing: Self.gap)
    #expect(size == CGSize(width: 84, height: 14 + Self.gap + 12))
    #expect(ChipFlow.size(of: [], width: 100, spacing: Self.gap) == .zero)
  }

  @Test(arguments: [
    (GlassAppearance.glass, true, true),
    (GlassAppearance.opaque, true, false),
    (GlassAppearance.glass, false, false),
    (GlassAppearance.opaque, false, false),
  ])
  func `chips are glass only where glass is drawn, and opaque with an edge elsewhere`(
    appearance: GlassAppearance,
    glassAvailable: Bool,
    isGlass: Bool,
  ) {
    let finish = KeywordChips.finish(appearance: appearance, glassAvailable: glassAvailable)
    #expect((finish == .glass(isInteractive: false)) == isGlass)
    #expect((finish.edge != nil) == !isGlass, "an opaque chip wears an edge, so its boundary shows")
  }

  @Test
  func `the keywords read to VoiceOver as one list, in order`() {
    let keywords = ["union", "a fair exchange"]
    #expect(KeywordChips.accessibilityLabel(for: keywords) == keywords.formatted(.list(type: .and)))
    #expect(KeywordChips.accessibilityLabel(for: []) == nil, "no keywords leave nothing for VoiceOver to land on")
  }

  @Test
  func `keywords draw as chips, and no keywords draw nothing`() throws {
    let drawn = try #require(Rendered.size(of: KeywordChips(keywords: ["union", "a fair exchange"]), width: 200))
    #expect(drawn.width > 0)
    #expect(drawn.height > 0)
    #expect(
      Rendered.size(of: KeywordChips(keywords: []), width: 200) == nil,
      "a meaning with no keywords shows no chips",
    )
  }

  @Test
  func `neighbouring chips merge, closer than the gap between groups`() {
    #expect(Spacing.chipMerge > Spacing.small, "chips set the small gap apart flow together")
    #expect(Spacing.chipMerge < Spacing.large)
  }

  // MARK: Private

  /// The gap between chips, in points.
  private static let gap: Double = 4
}
