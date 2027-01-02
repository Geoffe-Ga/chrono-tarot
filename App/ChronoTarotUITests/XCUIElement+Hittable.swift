import XCUIAutomation

/// Whether an element can be tapped, asked so that a wait that runs out
/// answers false and does not fail the test.
///
/// XCUITest's own `isHittable` fails the test when it cannot read where the
/// element is: "Activation point invalid and no suggested hit points based on
/// element frame". An `XCTWaiter` can cause that. When its time runs out while
/// its predicate is asking, it interrupts every read the question still has to
/// make, so XCUITest gets no frame, although the element is at rest in the
/// middle of the screen (#254). The runner's log then says "Interrupted by
/// waiter". A waiter asks about once a second, so one given a whole number of
/// seconds asks for the last time just as its time runs out, and a slow
/// simulator is still answering when it does. So these waits use no waiter,
/// and nothing interrupts a question.
///
/// Never ask `isHittable` in a predicate that a waiter evaluates.
///
/// Ask them of a control or a row, never of a list or a page: watchOS 27
/// reports a list on screen as not hittable, while watchOS 26 reports it as
/// hittable (#217), unless it has a `safeAreaBar`, as the Journal's has, even
/// an empty one. Its rows are hittable all the same, and it scrolls and pages
/// as before (#279). Ask a page `waitUntilOnScreen(timeout:)`.
@MainActor
extension XCUIElement {
  /// Whether the element's centre is on screen and it can be tapped now.
  /// `exists` can be true for a neighbouring page, whose centre is off screen
  /// (#89), and an element that something covers is not hittable.
  ///
  /// The frame comes first because `isHittable` alone is true of a row that
  /// shows only an edge at the screen's foot. It also means an element that
  /// scrolls or pages away is not asked about once its centre has left.
  ///
  /// Every wait and scroll uses this. A bare `isHittable` is only for an
  /// element the test has already found on screen, outside any waiter.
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
    wait(timeout: timeout) { isHittableOnScreen }
  }

  /// Waits until the element is off screen, covered or gone, and returns
  /// whether it was in time.
  func waitUntilNotHittable(timeout: TimeInterval) -> Bool {
    wait(timeout: timeout) { !isHittableOnScreen }
  }

  /// Waits until the element's centre is on screen, and returns whether it
  /// was in time. Ask it of a list or a page, whose `isHittable` is no guide
  /// (see above): a neighbouring page exists too, but lies off screen (#89).
  /// It compares frames, so it says nothing of whether something covers it.
  func waitUntilOnScreen(timeout: TimeInterval) -> Bool {
    wait(timeout: timeout) {
      guard let frame = frameIfPresent, !frame.isEmpty else {
        return false
      }

      return XCUIApplication().frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }
  }

  /// Waits until none of the element is beyond the screen's edge, and returns
  /// whether it was in time. It compares frames, so it can be asked of text,
  /// and says nothing of whether something covers the element.
  func waitUntilWhole(timeout: TimeInterval) -> Bool {
    wait(timeout: timeout) {
      guard let frame = frameIfPresent, !frame.isEmpty else {
        return false
      }

      return XCUIApplication().frame.contains(frame)
    }
  }

  /// Asks until the answer is yes or the time is up. The clock is read
  /// only between questions, so the last one is answered in full, and its
  /// answer counts. Each question waits for the app to reply, so this does not
  /// spin.
  private func wait(timeout: TimeInterval, until isSo: () -> Bool) -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + .seconds(timeout)
    repeat {
      if isSo() {
        return true
      }
    } while clock.now < deadline
    return false
  }
}
