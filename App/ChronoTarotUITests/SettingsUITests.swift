import XCTest

/// The gear on Draw opens Settings, with reversals and quick reveal both off
/// on a first launch (FR-SET-1).
///
/// It never changes a toggle: the launch pins every setting off, and a test
/// that wrote one would still leave the simulator's stored defaults alone
/// only by luck (QE-8).
final class SettingsUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testTheGearOpensSettingsWithBothTogglesOff() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    let gear = app.buttons["draw.settings"].firstMatch
    XCTAssertTrue(gear.isHittable, "the gear should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")

    gear.tap()
    let reversals = app.switches["settings.reversals"].firstMatch
    let quickReveal = app.switches["settings.quickReveal"].firstMatch
    XCTAssertTrue(reversals.waitForExistence(timeout: Self.timeout), "the gear should open Settings")
    XCTAssertTrue(quickReveal.exists, "Settings should offer quick reveal")
    XCTAssertEqual(reversals.value as? String, "0", "reversals should be off on a first launch")
    XCTAssertEqual(quickReveal.value as? String, "0", "quick reveal should be off on a first launch")
    keepScreenshot(of: app, named: "Settings")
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
