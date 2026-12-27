import XCTest

/// Whether an element can be tapped, asked so that one off screen or gone
/// answers false.
///
/// XCUITest's own `isHittable` can fail the test instead. It reads an
/// element's frame and its activation point at two moments, and falls back on
/// the visible part of the frame when the point is missing or lies outside it.
/// An element off screen has no visible part, so XCUITest then fails the test,
/// "Activation point invalid and no suggested hit points based on element
/// frame", where it usually answers false. A Buy button below the fold failed
/// CI that way (#45). An element on screen always has a visible part. So these
/// look at the frame first, and ask `isHittable` only of an element that is on
/// screen.
///
/// One small window is left: an element that leaves the screen after its frame
/// is read and before `isHittable` answers can still fail the test.
///
/// Ask them of a control or a row, never of a list or a page: watchOS 27
/// reports a list on screen as not hittable, while watchOS 26 reports it as
/// hittable (#217).
@MainActor
extension XCUIElement {
  /// Whether the element's centre is on screen and it can be tapped now.
  /// `exists` can be true for a neighbouring page, whose centre is off screen
  /// (#89), and an element that something covers is not hittable.
  ///
  /// Every wait and scroll uses this. A bare `isHittable` is only for an
  /// element the test has already found on screen.
  var isHittableOnScreen: Bool {
    guard let frame = frameIfPresent, !frame.isEmpty else {
      return false
    }

    let centre = CGPoint(x: frame.midX, y: frame.midY)
    return XCUIApplication().frame.contains(centre) && isHittable
  }

  /// The element's frame, or nil if the element is not there. `frame` fails
  /// the test for an element that goes after `exists` is asked; a snapshot
  /// throws instead. `exists` comes first because it answers at once, while a
  /// snapshot of a missing element takes two seconds to throw.
  var frameIfPresent: CGRect? {
    guard exists else {
      return nil
    }

    do {
      return try snapshot().frame
    } catch {
      return nil
    }
  }

  /// Waits until the element is on screen and hittable, and returns whether
  /// it was in time.
  func waitUntilHittable(timeout: TimeInterval) -> Bool {
    wait(untilHittable: true, timeout: timeout)
  }

  /// Waits until the element is off screen, covered or gone, and returns
  /// whether it was in time.
  func waitUntilNotHittable(timeout: TimeInterval) -> Bool {
    wait(untilHittable: false, timeout: timeout)
  }

  private func wait(untilHittable expected: Bool, timeout: TimeInterval) -> Bool {
    // XCTest evaluates the predicate on the main thread, where it waits.
    let predicate = NSPredicate { _, _ in
      MainActor.assumeIsolated { self.isHittableOnScreen == expected }
    }
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }
}
