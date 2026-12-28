import XCTest

/// Restore Purchases is in Settings and on the page of a deck not owned
/// (IAP-5, FR-SET-1), and says how it ended.
///
/// A Debug build's store holds no purchase of the wearer's, so it finds none
/// and asks for no password.
final class RestoreUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testRestoreInSettingsAndOnADecksPageSaysNothingWasFound() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.buttons["draw.button"].waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    let row = app.buttons["decks.premium-test"].firstMatch
    app.reach(row)
    row.tap()
    XCTAssertTrue(app.staticTexts["deck.name"].waitForExistence(timeout: Self.timeout), "the row should open its page")
    let button = app.buttons["deck.restore"].firstMatch
    app.reach(button, whole: true)
    let buy = app.buttons["deck.buy"].firstMatch
    XCTAssertEqual(button.frame.midX, buy.frame.midX, accuracy: 1, "Restore Purchases should line up with Buy")
    restore(with: "deck.restore", in: app, screen: "a deck's page")

    app.buttons["BackButton"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["deck.name"].waitForNonExistence(timeout: Self.timeout), "Back should close the page")
    restore(with: "decks.restore", in: app, screen: "Settings")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Taps the button and reads the line it brings, with a picture of each.
  /// The line must be in sight with no scrolling: a haptic alone would be the
  /// only sign of a failure otherwise (UX-5).
  @MainActor
  private func restore(with identifier: String, in app: XCUIApplication, screen: String) {
    let button = app.buttons[identifier].firstMatch
    app.reach(button, whole: true)
    let line = app.staticTexts["decks.restore.nothing"].firstMatch
    XCTAssertFalse(line.exists, "\(screen) should say nothing before it is asked")
    keepScreenshot(of: app, named: "Restore, \(screen)")
    button.tap()
    XCTAssertTrue(line.waitForExistence(timeout: Self.timeout), "\(screen) should say how the restore ended")
    XCTAssertEqual(line.label, "No purchases were found for this Apple Account")
    let isWhole = line.waitUntilWhole(timeout: Self.timeout)
    XCTAssertTrue(isWhole, "\(screen) should show the whole line: \(line.frame) in \(app.frame)")
    keepScreenshot(of: app, named: "Restore, \(screen), nothing found")
  }

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
