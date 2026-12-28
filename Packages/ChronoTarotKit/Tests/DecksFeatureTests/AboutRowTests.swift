import SwiftUI
import Testing
import TestSupport
@testable import DecksFeature

/// The row that opens About keeps its words and its chevron on the narrowest
/// watch and at the largest text (A11Y-2). On the Mac the accessibility size
/// is drawn at the default one, so that case is real on the watch simulator
/// legs (`Rendered`).
@MainActor
struct AboutRowTests {
  // MARK: Internal

  @Test(arguments: [DynamicTypeSize.large, .accessibility5])
  func `the row fits the narrowest watch and is never cut off`(size: DynamicTypeSize) throws {
    let sized = Self.row.dynamicTypeSize(size)
    let whole = try #require(Rendered.size(of: sized, width: Self.narrowest))
    #expect(whole.width <= Self.narrowest)
    let squeezed = try #require(Rendered.size(of: sized, width: Self.narrowest, height: 10))
    #expect(squeezed.height == whole.height)
  }

  @Test
  func `a chevron at its trailing edge says it leads on`() throws {
    let width = 300.0
    let drawn = try #require(Rendered.drawnBox(of: Self.row, width: width, height: 60))
    #expect(drawn.maxX > width - 20, "\(drawn)")
    #expect(drawn.minX < 20, "\(drawn)")
  }

  // MARK: Private

  /// The width a 40 mm watch leaves a list row's content, as in
  /// `DeckRowTests`.
  private static let narrowest = 130.0

  private static var row: some View {
    AboutRow {
      // Nothing opens in this test.
    }
    .buttonStyle(.plain)
  }
}
