import XCTest

/// A UI test can launch the app with Reduce Motion on (QE-8, re: #188), and
/// the features then choose their cross-fades (UX-2).
///
/// It launches with `-ChronoTarotUITestReduceMotion`, which Debug builds
/// answer by turning Reduce Motion on below the app's root, through the
/// environment every feature reads, and by asking the draw stage for a
/// one-point probe, `debug.revealStyle`, whose value is the reveal style the
/// stage chose from the Reduce Motion it read itself (re: #195). The probe
/// sits in the reveal, not at the root, so finding "cross-fade" proves the
/// reveal saw the override. Reduce Motion is the system's setting, so the
/// probe is what a UI test can read: an animation's look is not visible to
/// accessibility, and timing one would be flaky.
///
/// It then draws a card with every setting off and the journal in memory,
/// and without `-ChronoTarotUITestHoldReveal`, so the cross-fade reveal runs
/// to its end by itself and the revealed card's info button appears.
final class ReduceMotionUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testALaunchWithReduceMotionRevealsTheCardByCrossFade() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.reduceMotion + XCUIApplication.inMemoryJournal
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")

    let probe = app.descendants(matching: .any)["debug.revealStyle"]
    XCTAssertTrue(probe.waitForExistence(timeout: Self.timeout), "the launch argument should turn the override on")
    XCTAssertEqual(probe.value as? String, "cross-fade", "the draw stage should read Reduce Motion on")

    XCTAssertTrue(drawButton.isHittable, "Draw should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")
    XCTAssertFalse(app.buttons["draw.card"].exists, "the first-touch tap should not draw")

    // With Reduce Motion on, the orb fades into the outline and the card
    // fades in face up, and the reveal ends by itself.
    drawButton.tap()
    let info = app.buttons["draw.info"]
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "the cross-fade reveal should end on the card")
    XCTAssertTrue(app.buttons["draw.card"].exists, "the revealed card should be on screen")
    XCTAssertEqual(probe.value as? String, "cross-fade", "Reduce Motion should stay on for the whole launch")
    keepScreenshot(of: app, named: "Draw, revealed with Reduce Motion on")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
