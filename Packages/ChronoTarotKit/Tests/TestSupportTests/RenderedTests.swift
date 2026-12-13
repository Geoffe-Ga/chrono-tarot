import SwiftUI
import Testing
@testable import TestSupport

/// `Rendered` measures what a view draws, offered a size or its ideal one,
/// and finds the box of the pixels it draws, past its frame included.
@MainActor
struct RenderedTests {
  @Test
  func `a view is measured at the size it takes for what it is offered`() throws {
    let square = Color.clear.frame(width: 30, height: 20)
    #expect(try #require(Rendered.size(of: square)) == CGSize(width: 30, height: 20))
    let flexible = Color.clear
    #expect(try #require(Rendered.size(of: flexible, width: 50, height: 12)) == CGSize(width: 50, height: 12))
  }

  @Test
  func `a view that draws nothing has no size`() {
    #expect(Rendered.size(of: EmptyView()) == nil)
  }

  @Test
  func `a view that fills its frame is drawn in exactly its frame`() throws {
    let filled = Rectangle().frame(width: 30, height: 20)
    let drawn = try #require(Rendered.drawnBox(of: filled, width: 30, height: 20))
    #expect(drawn == CGRect(x: 0, y: 0, width: 30, height: 20))
  }

  /// What a view draws past its frame is counted where it is drawn: the
  /// canvas is three times the frame each way, so up to a frame's width
  /// and height past each edge.
  @Test
  func `what a view draws past its frame is found outside the frame`() throws {
    let square = Rectangle().frame(width: 10, height: 10).offset(x: -10, y: 20).frame(width: 20, height: 20)
    let drawn = try #require(Rendered.drawnBox(of: square, width: 20, height: 20))
    #expect(drawn == CGRect(x: -5, y: 25, width: 10, height: 10))
  }

  /// A pixel counts once the view covers an eighth of it: the faint streaks
  /// a turned card leaves, at an alpha of 12 or less, are not the card, and
  /// a fill a little over an eighth is.
  @Test
  func `pixels covered less than an eighth are not counted, and an eighth or more are`() throws {
    #expect(Rendered.covered == 32)
    let faint = Rectangle().opacity(12.0 / 255).frame(width: 10, height: 10)
    #expect(try #require(Rendered.drawnBox(of: faint, width: 10, height: 10)) == .zero)
    let eighth = Rectangle().opacity(40.0 / 255).frame(width: 10, height: 10)
    let drawn = try #require(Rendered.drawnBox(of: eighth, width: 10, height: 10))
    #expect(drawn == CGRect(x: 0, y: 0, width: 10, height: 10))
  }

  @Test
  func `a clear view covers no pixels and a view that draws nothing has no box`() throws {
    #expect(try #require(Rendered.drawnBox(of: Color.clear, width: 10, height: 10)) == .zero)
    #expect(Rendered.drawnBox(of: EmptyView(), width: 10, height: 10) == nil)
  }
}
