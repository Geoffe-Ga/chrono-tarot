import SwiftUI
import Testing
import TestSupport

/// `Rendered` measures what a view draws, offered a size or its ideal one.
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
}
