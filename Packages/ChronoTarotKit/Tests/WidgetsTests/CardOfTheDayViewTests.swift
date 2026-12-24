import Foundation
import Testing
import WidgetKit
@testable import Widgets

/// The widget's view and configuration lay out on stub data, so no layout
/// path is left unbuilt (QE-9).
@MainActor
struct CardOfTheDayViewTests {
  @Test
  func `the invitation lays out`() {
    _ = CardOfTheDayView(entry: StubProvider.entry).body
  }

  @Test
  func `the widget configures itself around any provider of its entries`() {
    _ = CardOfTheDayConfiguration.make(provider: StubProvider())
  }
}

// MARK: - StubProvider
