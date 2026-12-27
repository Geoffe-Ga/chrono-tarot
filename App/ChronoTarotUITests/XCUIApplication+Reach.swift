import XCTest

@MainActor
extension XCUIApplication {
  /// How long an element may take to appear before a test scrolls for it.
  private static let settle: TimeInterval = 2

  /// More swipes than any page of the app is screens long.
  private static let swipesToReach = 6

  /// Scrolls until `element` is on screen and hittable, and no further: a
  /// watch list builds its rows as they come near, so it may not exist
  /// before. Each swipe is a gesture the simulator may drop (#217), so one
  /// is made only while the element is not there, and a dropped one is made
  /// again.
  func reach(_ element: XCUIElement) {
    var swipes = 0
    var isReached = element.waitUntilHittable(timeout: Self.settle)
    while !isReached, swipes < Self.swipesToReach {
      swipeUp(velocity: .slow)
      swipes += 1
      isReached = element.waitUntilHittable(timeout: Self.settle)
    }
    XCTAssertTrue(isReached, "\(element) should come on screen")
  }
}
