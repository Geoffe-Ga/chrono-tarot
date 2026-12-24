import XCUIAutomation

@MainActor
extension XCUIApplication {
  /// A height in the status bar, as a part of the screen's: above every
  /// row of a list, on every watch.
  static let statusBarHeight: CGFloat = 0.04

  /// Spends the simulator's first synthesized touch on an empty part of the
  /// screen, so that no gesture a test depends on is the first one (#87).
  ///
  /// On the watchOS 26.2 simulator runtime, backboardd registers the first
  /// virtual digitizer XCTest attaches after a boot twice: once as matched and
  /// once as "unknown digitizer". That touch's events can then be split between
  /// the two registrations and dropped ("didn't see a previous touch down …
  /// skipping event"), so the tap never reaches the app. Spending the first
  /// touch here leaves that race with a tap whose outcome does not matter.
  ///
  /// It does not end the race. XCTest attaches a new digitizer for every
  /// gesture, and a later one can be registered twice too. Two are known, both
  /// on CI's watchOS 26: a tap on a Journal row (run 51439695606) and a swipe
  /// to the Journal (run 51567776282), each dropped (#217). It is in the
  /// simulator, before the app sees a whole touch, and no test can prevent
  /// it, so a test makes no gesture it does not need (``openOn(_:)``). To
  /// tell it from an app bug, look in the result bundle's device log for
  /// backboardd's "unknown digitizer" at the time of the lost gesture.
  ///
  /// Call it after `launch()` and before the first gesture a test depends on.
  /// On Draw it taps the band between the status bar and the content. On a
  /// page that is a list, rows fill that band, so tap at ``statusBarHeight``.
  /// Each test then checks that the tap changed nothing, so a layout that puts
  /// a control there fails the test instead of passing by luck.
  ///
  /// Remove it once the pinned watchOS 26 runtime no longer registers the
  /// first digitizer twice (#97).
  func spendFirstTouch(atHeight height: CGFloat = 0.25) {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: height)).tap()
  }
}
