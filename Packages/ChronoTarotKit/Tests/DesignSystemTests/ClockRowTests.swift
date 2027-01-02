import Testing
import TestSupport
@testable import DesignSystem

/// What Draw lays level with the clock (docs/SPEC.md 6.1, #281).
struct ClockRowTests {
  /// Centred in the clock's strip where it is taller than a tap target, as on
  /// the 46 mm watch, and at the very top where it is not, as on the 40 mm
  /// one, whose strip is 40 points: there the last 4 points lie in the page's
  /// padding.
  @Test(arguments: [(53.0, 4.5), (44.0, 0.0), (40.0, 0.0)])
  func `a row is centred in the clock's strip, and never above the screen`(barHeight: Double, expected: Double) {
    #expect(ClockRow.top(barHeight: barHeight) == expected)
  }

  @Test
  func `a control with a word is wider than a tap target`() {
    #expect(ClockRow.wordWidth == 55)
    #expect(ClockRow.wordWidth > Spacing.tapTarget)
  }

  /// The row is laid over its page, never in a stack with it, so showing or
  /// hiding it cannot move what is under it: the orb stays where it is until
  /// it morphs (re: #133).
  @Test
  func `the row lies over the page and moves nothing`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/ClockRowLayout.swift")
    #expect(lines.contains("content.overlay(alignment: .topLeading) {"))
    #expect(lines.contains("row().offset(y: ClockRow.top(barHeight: barHeight) - barHeight)"))
    let view = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")
    let body = try #require(Repository.block(startingWith: "public var body: some View {", in: view))
    #expect(body.contains(".clockRow {"))
  }
}
