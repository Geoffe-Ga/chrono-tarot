import XCUIAutomation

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
  /// and leave the app on Draw (#217, ``spendFirstTouch()``), so a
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
