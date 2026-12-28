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
  /// It swipes, and does not turn the Digital Crown, because that is no safer:
  /// on watchOS 26.2, XCTest attaches a digitizer for a turn of the Crown as it
  /// does for a touch (#97). Where the test then taps the element, use
  /// ``scrollAndTap(_:)``, which needs no swipe.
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

  /// Scrolls until `element` exists, on screen or below its foot, and fails
  /// the test if it never does. A list has not built a row far below its foot,
  /// and only then does this swipe. An element that exists can be read, and
  /// `tap()` needs no more, so it takes fewer gestures than ``reach(_:whole:)``.
  func scrollUntilExists(_ element: XCUIElement) {
    var swipes = 0
    var exists = element.waitForExistence(timeout: Self.settle)
    while !exists, swipes < Self.swipesToReach {
      swipeUp(velocity: .slow)
      swipes += 1
      exists = element.waitForExistence(timeout: Self.settle)
    }
    XCTAssertTrue(exists, "\(element) should be in what scrolls")
  }

  /// Taps `element`, which may lie below the screen's foot, with no swipe to
  /// bring it up: `tap()` scrolls to an element that exists through
  /// accessibility, which attaches no digitizer, so there is one gesture fewer
  /// for the simulator to drop (#97).
  func scrollAndTap(_ element: XCUIElement) {
    scrollUntilExists(element)
    element.tap()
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
