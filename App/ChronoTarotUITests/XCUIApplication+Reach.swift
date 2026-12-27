import XCTest

@MainActor
extension XCUIApplication {
  /// How long an element may take to appear before a test scrolls for it.
  private static let settle: TimeInterval = 2

  /// More swipes than any page of the app is screens long.
  private static let swipesToReach = 6

  /// Scrolls until `element` is on screen and hittable, and no further, and
  /// fails the test if it never is: a watch list builds its rows as they come
  /// near, so it may not exist before. Each swipe is a gesture the simulator
  /// may drop (#217), so one is made only while the element is not there, and
  /// a dropped one is made again.
  ///
  /// With `whole`, it scrolls until none of the element is below the screen's
  /// foot. A control is at least a tap target tall, so one that is whole on
  /// screen reaches above the safe area at the foot, and the accessibility
  /// audit sees it (#57).
  func reach(_ element: XCUIElement, whole: Bool = false) {
    var swipes = 0
    var isReached = hasReached(element, whole: whole)
    while !isReached, swipes < Self.swipesToReach {
      swipeUp(velocity: .slow)
      swipes += 1
      isReached = hasReached(element, whole: whole)
    }
    XCTAssertTrue(isReached, "\(element) should come on screen\(whole ? ", whole" : "")")
  }

  /// Whether `element` comes on screen, and with `whole`, with none of it
  /// below the screen's foot.
  private func hasReached(_ element: XCUIElement, whole: Bool) -> Bool {
    guard element.waitUntilHittable(timeout: Self.settle) else {
      return false
    }
    guard whole else {
      return true
    }
    guard let foot = element.frameIfPresent?.maxY else {
      return false
    }

    return foot <= frame.maxY
  }
}
