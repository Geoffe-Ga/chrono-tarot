import XCTest

@MainActor
extension XCUIApplication {
  /// How long an element may take to appear before a test scrolls for it.
  private static let settle: TimeInterval = 2

  /// More drags than it takes to cross any page of the app.
  private static let dragsToReach = 15

  /// The two ends of a drag, as parts of the screen's height.
  private static let upperRest: CGFloat = 0.4
  private static let lowerRest: CGFloat = 0.8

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

  /// Scrolls until `element` is clear of `bar`, which stays at the screen's
  /// foot while the page scrolls under it, and fails the test if it never is.
  func reach(_ element: XCUIElement, above bar: XCUIElement) {
    var drags = 0
    var isClear = isAbove(element, bar)
    while !isClear, drags < Self.dragsToReach {
      dragUp()
      drags += 1
      isClear = isAbove(element, bar)
    }
    XCTAssertTrue(isClear, "\(element) should scroll clear of \(bar)")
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
  /// for the simulator to drop (#97). It does not scroll one that is on
  /// screen but under the bar, so ``tapBelowBar(_:)`` refuses that one.
  func scrollAndTap(_ element: XCUIElement) {
    scrollUntilExists(element)
    tapBelowBar(element)
  }

  /// Taps `element`, a control in what scrolls, and fails the test instead if
  /// it reaches up to the bar's Close or Back button.
  ///
  /// `tap()` moves its touch off the centre of an element that the bar partly
  /// covers, to a part it takes to be clear. On watchOS 27 that part was the
  /// rim of Close, so a tap on a row of Settings closed Settings (#58).
  func tapBelowBar(_ element: XCUIElement) {
    if let overlap = overlapWithBar(of: element) {
      XCTFail("\(element) should be clear of the bar's button before a tap: \(overlap)")
      return
    }

    element.tap()
  }

  /// Scrolls back up until `element` is clear of the bar's button, and fails
  /// the test if it never is. It makes no gesture for one that is clear.
  func bringBelowBar(_ element: XCUIElement) {
    var drags = 0
    var overlap = overlapWithBar(of: element)
    while overlap != nil, drags < Self.dragsToReach {
      drag(from: Self.upperRest, to: Self.lowerRest)
      drags += 1
      overlap = overlapWithBar(of: element)
    }
    XCTAssertNil(overlap, "\(element) should come clear of the bar's button")
  }

  /// How `element` meets the bar's Close or Back button, in words, or nil if
  /// it is below it or beside it. One that has scrolled out above meets it too.
  private func overlapWithBar(of element: XCUIElement) -> String? {
    guard let frame = element.frameIfPresent else {
      return nil
    }

    for identifier in ["BackButton", "Close"] {
      // A page pushed in a sheet leaves the sheet's own button in the tree.
      let button = buttons[identifier].firstMatch
      guard let bar = button.frameIfPresent, frame.minY < bar.maxY, frame.minX < bar.maxX, frame.maxX > bar.minX else {
        continue
      }

      return "\(frame) meets \(identifier) at \(bar)"
    }
    return nil
  }

  /// Scrolls down by less than half a screen.
  private func dragUp() {
    drag(from: Self.lowerRest, to: Self.upperRest)
  }

  /// Drags up or down the middle of the screen, between two parts of its
  /// height. The finger rests before it lifts, so the page does not run on.
  private func drag(from start: CGFloat, to end: CGFloat) {
    let origin = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: start))
    let target = coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: end))
    origin.press(forDuration: 0, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.2)
  }

  /// Whether the whole of `element` lies above `bar`.
  private func isAbove(_ element: XCUIElement, _ bar: XCUIElement) -> Bool {
    guard
      element.waitForExistence(timeout: Self.settle),
      let foot = element.frameIfPresent?.maxY,
      let top = bar.frameIfPresent?.minY
    else {
      return false
    }

    return foot <= top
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
