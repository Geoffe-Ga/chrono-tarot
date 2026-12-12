import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The card detail heading: a title over one line of details, so the
/// heading fits beside the art on the smallest watch (S1, owner ruling on
/// #36, 2026-12-12).
@MainActor
struct CardDetailHeadingTests {
  // MARK: Internal

  @Test
  func `no details make no line, and one detail is the line`() {
    #expect(CardDetailHeading<Text>.line(of: []) == nil)
    #expect(CardDetailHeading<Text>.line(of: [Self.upright]) == Self.upright.text)
  }

  @Test
  func `the details are set off by dots, in order`() {
    let line = CardDetailHeading<Text>.line(of: [Self.upright, Self.numeral, Self.group])
    let dot = Text(verbatim: " · ")
    let first = Text("\(Self.upright.text)\(dot)\(Self.numeral.text)")
    let expected = Text("\(first)\(dot)\(Self.group.text)")
    #expect(line == expected)
    #expect(line != CardDetailHeading<Text>.line(of: [Self.group, Self.numeral, Self.upright]))
  }

  @Test
  func `the line read aloud holds only the spoken details, and is nothing when none is spoken`() {
    let spoken = CardDetailHeading<Text>.spokenLine(of: [Self.upright, Self.numeral, Self.group])
    #expect(spoken == CardDetailHeading<Text>.line(of: [Self.numeral, Self.group]))
    #expect(CardDetailHeading<Text>.spokenLine(of: [Self.upright]) == nil)
    #expect(CardDetailHeading<Text>.spokenLine(of: []) == nil)
  }

  /// Three short details take no more height than one: they share a line,
  /// not one line each.
  @Test
  func `short details share one line`() throws {
    let one = try #require(Rendered.size(of: Self.heading([Self.group]), width: Self.width))
    let three = try #require(Rendered.size(
      of: Self.heading([Self.upright, Self.numeral, Self.group]),
      width: Self.width,
    ))
    #expect(three.height == one.height)
  }

  /// The title is set in the detail page's own title style, smaller than
  /// Draw's card title, so it fits beside the narrowed art.
  @Test
  func `the title is set smaller than Draw's card title`() throws {
    let title = Text(verbatim: "Placeholder major.21")
    let heading = try #require(Rendered.size(of: CardDetailHeading(details: []) { title }, width: Self.width))
    let large = try #require(Rendered.size(of: title.font(Typography.cardTitle), width: Self.width))
    #expect(heading.height < large.height)
  }

  // MARK: Private

  /// Wide enough for three short details on one line.
  private static let width = 400.0

  private static let upright = CardDetailHeadingDetail(Text(verbatim: "Upright"), isSpoken: false)
  private static let numeral = CardDetailHeadingDetail(Text(verbatim: "XXI"))
  private static let group = CardDetailHeadingDetail(Text(verbatim: "Major"))

  private static func heading(_ details: [CardDetailHeadingDetail]) -> some View {
    CardDetailHeading(details: details) { Text(verbatim: "Card") }
  }
}
