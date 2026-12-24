import XCTest

@MainActor
extension XCUIApplication {
  /// A page a UI test can open the app on, other than Draw.
  enum Page: String {
    case reference
    case journal
  }

  /// The launch arguments that open the app on `page`, for a test of what
  /// that page shows or does.
  ///
  /// Every swipe is a chance for the watchOS 26 simulator to drop a touch
  /// and leave the app on Draw (#217, ``spendFirstTouch(atHeight:)``), so a
  /// test swipes to a page only if paging is what it checks, or if it needs
  /// what an earlier page did in the same launch. `SmokeUITests` swipes to
  /// the Journal and `ReferenceUITests` to Reference; the page loads the
  /// same way however it is reached (`LiveLaunchTests` in ChronoTarotKit).
  ///
  /// Debug builds alone read the argument, and the archive guard fails a
  /// Release that holds its text. It is `DebugLaunchHooks.openOn` in
  /// ChronoTarotKit, which this target cannot import.
  static func openOn(_ page: Page) -> [String] {
    ["-ChronoTarotUITestOpenOn", page.rawValue]
  }
}

@MainActor
extension XCUIElement {
  /// Waits until the element is on screen and hittable, and returns whether
  /// it was in time. `exists` can be true for a neighbouring page, so a test
  /// checks with this that the app opened on the page it asked for (#89).
  ///
  /// Ask it of a control or a row, never of a list or a page: watchOS 27
  /// reports a list on screen as not hittable, so the wait always runs out,
  /// while watchOS 26 reports it as hittable (#217).
  func waitUntilHittable(timeout: TimeInterval) -> Bool {
    let hittable = NSPredicate(format: "hittable == true")
    let expectation = XCTNSPredicateExpectation(predicate: hittable, object: self)
    return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
  }
}
