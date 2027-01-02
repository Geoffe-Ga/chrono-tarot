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
  /// It taps the status bar, above every row of a list and above Draw's card
  /// of the day and gear, and between the Journal's Select and the clock, on
  /// every watch at the default text size. At `.accessibility5` Select is wide
  /// enough on 40 mm to take the tap.
  /// Each test then checks that the tap changed nothing, so a layout that puts
  /// a control there fails the test instead of passing by luck.
  ///
  /// Remove it once the pinned watchOS 26 runtime no longer registers the
  /// first digitizer twice (#97).
  func spendFirstTouch() {
    coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: Self.statusBarHeight)).tap()
  }

  /// A height in the status bar, as a part of the screen's.
  private static let statusBarHeight: CGFloat = 0.04
}
