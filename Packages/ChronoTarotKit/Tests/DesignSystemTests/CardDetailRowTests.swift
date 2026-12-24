import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// Where card detail's row puts the art and the heading (docs/SPEC.md 6.3).
/// `Rendered` reports a view's size, not where its parts sit, so the row
/// decides its frames in ``CardDetailRow/frames(origin:rowWidth:budget:aspectRatio:headingHeight:)``,
/// which these tests read, and places its views at them, which the source
/// pins below.
@MainActor
struct CardDetailRowTests {
  // MARK: Internal

  /// In a row 200 wide at (10, 20), with room to spare: the art takes its
  /// full 0.36, 72 wide and 144 high at an aspect ratio of 0.5, at the
  /// row's corner, and the heading the 120 points right of it, a medium gap
  /// away, both from the row's top.
  @Test
  func `the heading sits right of the art, a gap away, and both start at the row's top`() {
    let frames = CardDetailRow.frames(
      origin: CGPoint(x: 10, y: 20),
      rowWidth: 200,
      budget: nil,
      aspectRatio: 0.5,
    ) { _ in 30 }
    #expect(frames.art == CGRect(x: 10, y: 20, width: 72, height: 144))
    #expect(frames.heading == CGRect(x: 90, y: 20, width: 120, height: 30))
    #expect(
      Double(frames.heading.minX) == Double(frames.art.maxX) + Spacing.medium,
      "the heading never overlaps the art",
    )
    #expect(frames.heading.maxX == 210, "the heading ends at the row's trailing edge")
    #expect(frames.size == CGSize(width: 200, height: 144), "as tall as the taller of the two")
  }

  /// The heading is measured at the width it is placed at, and sets the
  /// row's height when it is the taller.
  @Test
  func `a heading taller than the art sets the row's height`() {
    let frames = CardDetailRow.frames(origin: .zero, rowWidth: 200, budget: nil, aspectRatio: 0.5) { width in
      width == 120 ? 300 : 0
    }
    #expect(frames.heading.height == 300)
    #expect(frames.size.height == 300)
  }

  /// Offered no width, as in an ideal-size pass, the row is given SwiftUI's
  /// stand-in of 10 points, narrower than the narrowest art. It then
  /// reports the width it draws, the 44-point art and the gap beside it,
  /// never the 10 it was given, so nothing it draws lies outside its frame.
  @Test
  func `offered no width, the row is as wide as the art it draws`() throws {
    let frames = CardDetailRow.frames(origin: .zero, rowWidth: 10, budget: 100, aspectRatio: Self.aspectRatio) { _ in
      120
    }
    #expect(Double(frames.art.width) == CardDetailMetrics.minimumArtWidth)
    #expect(frames.heading.width == 0)
    #expect(frames.size == CGSize(width: 52, height: 120))

    let row = CardDetailRow(budget: 100, aspectRatio: Self.aspectRatio) {
      Color.clear
      StepHeading(narrowerThan: 1, tall: 120, short: 70) { EmptyView() }
    }
    let drawn = try #require(Rendered.size(of: row))
    #expect(drawn == CGSize(width: 52, height: 120), "drawn \(drawn)")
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

  /// The row places its views at the frames the tests above check, which
  /// building it off screen cannot show. Each line is matched whole, after
  /// trimming, so reformatting the file around it does not break the pin,
  /// and a change to what a line places does.
  @Test(arguments: [
    "let frames = measuredFrames(rowWidth: Double(bounds.width), origin: bounds.origin, subviews: subviews)",
    "subviews[0].place(at: frames.art.origin, proposal: ProposedViewSize(frames.art.size))",
    "let headingProposal = ProposedViewSize(width: frames.heading.width, height: nil)",
    "subviews[1].place(at: frames.heading.origin, proposal: headingProposal)",
    "let width = Double(proposal.replacingUnspecifiedDimensions().width)",
    "return measuredFrames(rowWidth: width, origin: .zero, subviews: subviews).size",
  ])
  func `the row places its views at the frames it decides`(line: String) throws {
    let present = try Self.lines.contains(line)
    #expect(present, "CardDetailRow.swift must have \(line) as a line of its own")
  }

  /// The row places each of its two views once, and nothing else: a third
  /// `place`, of either view at another frame, would pass the pins above,
  /// which only check that the right lines are there.
  @Test
  func `the row places each of its two views once`() throws {
    let places = try Self.lines.count { $0.contains(".place(") }
    #expect(places == 2, "CardDetailRow.swift places views \(places) times")
  }

  // MARK: Private

  /// The development pack's art, 11 wide by 19 high.
  private static let aspectRatio = 11.0 / 19.0

  /// The trimmed lines of CardDetailRow.swift.
  private static var lines: [String] {
    get throws {
      try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/CardDetailRow.swift")
    }
  }
}
