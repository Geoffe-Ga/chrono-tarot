import XCTest

@MainActor
extension XCUIApplication {
  /// How long an element may take to appear before a test scrolls for it.
  private static let settle: TimeInterval = 2

  /// More drags than it takes to cross any page of the app.
  private static let dragsToReach = 15

  /// Scrolls until `element` is on screen and hittable, and no further, and
  /// fails the test if it never is: a watch list builds its rows as they come
  /// near, so it may not exist before. Each drag is a gesture the simulator
  /// may drop (#217), so one is made only while the element is not there, and
  /// a dropped one is made again.
  ///
  /// It only ever goes down the page, so it must not pass the element: a
  /// swipe did, whose fling carried a row of Settings from below the screen
  /// to above it in one go (#60).
  ///
  /// It drags, and does not turn the Digital Crown, because that is no safer:
  /// on watchOS 26.2, XCTest attaches a digitizer for a turn of the Crown as it
  /// does for a touch (#97). Where the test only taps the element next, use
  /// ``scrollAndTap(_:)``, which needs fewer drags.
  ///
  /// With `whole`, it scrolls until none of the element is below the screen's
  /// foot. A control is at least a tap target tall, so one that is whole on
  /// screen reaches above the safe area at the foot, and the accessibility
  /// audit sees it (#57).
  func reach(_ element: XCUIElement, whole: Bool = false) {
    var drags = 0
    var isReached = hasReached(element, whole: whole)
    while !isReached, drags < Self.dragsToReach {
      dragUp()
      drags += 1
      isReached = hasReached(element, whole: whole)
    }
    XCTAssertTrue(isReached, "\(element) should come on screen\(whole ? ", whole" : "")")
  }

  /// Scrolls until `element` exists, on screen or below its foot, and fails
  /// the test if it never does. A list has not built a row far below its foot,
  /// and only then does this drag. An element that exists can be read, and
  /// `tap()` needs no more, so it takes fewer gestures than ``reach(_:whole:)``.
  func scrollUntilExists(_ element: XCUIElement) {
    var drags = 0
    var exists = element.waitForExistence(timeout: Self.settle)
    while !exists, drags < Self.dragsToReach {
      dragUp()
      drags += 1
      exists = element.waitForExistence(timeout: Self.settle)
    }
    XCTAssertTrue(exists, "\(element) should be in what scrolls")
  }

  /// Taps `element`, which may lie below the screen's foot, with no drag to
  /// bring it up: `tap()` scrolls to an element that exists through
  /// accessibility, which attaches no digitizer, so there is one gesture fewer
  /// for the simulator to drop (#97).
  func scrollAndTap(_ element: XCUIElement) {
    scrollUntilExists(element)
    element.tap()
  }

  /// Scrolls down by less than half a screen. The finger rests before it
  /// lifts, so the page does not run on.
  private func dragUp() {
    let start = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
    let end = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
    start.press(forDuration: 0, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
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
