import XCUIAutomation

@MainActor
extension XCUIApplication {
  /// Spends the simulator's first synthesized touch on an empty part of the
  /// screen, so that no gesture a test depends on is the first one (#87).
  ///
  /// On the watchOS 26.2 simulator runtime, backboardd registers the first
  /// virtual digitizer XCTest attaches after a boot twice: once as matched and
  /// once as "unknown digitizer". That touch's events can then be split between
  /// the two registrations and dropped ("didn't see a previous touch down …
  /// skipping event"), so the tap never reaches the app. Every later digitizer
  /// is registered once. Spending the first touch here leaves the race with a
  /// tap whose outcome does not matter.
  ///
  /// Call it after `launch()` and before the first gesture a test depends on.
  /// It taps the band between the status bar and the content. Each test then
  /// checks that the tap changed nothing, so a layout that puts a control there
  /// fails the test instead of passing by luck.
  ///
  /// Remove it once the pinned watchOS 26 runtime no longer registers the
  /// first digitizer twice (#97).
  func spendFirstTouch() {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
  }
}
