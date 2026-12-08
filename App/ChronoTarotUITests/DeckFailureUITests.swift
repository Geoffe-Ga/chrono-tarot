import XCTest

/// A deck that fails to load shows the failure screen, and Retry recovers it
/// without a relaunch (FR-DRAW-8).
///
/// The bundled deck never fails on its own, so the test launches with the
/// Debug-only argument that makes the app's deck source fail its first read
/// and serve the bundled decks after that (QE-8). Release builds compile the
/// argument out, and the archive guard fails an archive that contains it.
final class DeckFailureUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testRetryRecoversADeckThatFailedToLoad() {
    let app = XCUIApplication()
    app.launchArguments = [Self.failFirstDeckLoad]
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let heading = app.staticTexts["draw.deckFailed"]
    XCTAssertTrue(heading.waitForExistence(timeout: Self.timeout), "a deck that failed should show the failure screen")
    XCTAssertTrue(app.staticTexts["draw.deckFailedMessage"].exists, "the failure screen should explain itself")
    XCTAssertFalse(app.buttons["draw.button"].exists, "Draw should not be offered while the deck has failed")

    let retry = app.buttons["draw.retry"]
    XCTAssertTrue(retry.isHittable, "Retry should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(heading.exists, "the first-touch tap should leave the failure screen in place")
    keepScreenshot(of: app, named: "Deck failed")

    retry.tap()
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "Retry should load the deck and bring back Draw")
    XCTAssertFalse(heading.exists, "a deck that loaded should clear the failure screen")

    drawButton.tap()
    let revealed = app.staticTexts["draw.revealed"]
    XCTAssertTrue(revealed.waitForExistence(timeout: Self.timeout), "the recovered deck should draw a card")
    XCTAssertFalse(revealed.label.isEmpty)
    keepScreenshot(of: app, named: "Drawn after Retry")
  }

  // MARK: Private

  /// The Debug-only launch argument, as `CompositionRoot.live()` reads it.
  private static let failFirstDeckLoad = "-ChronoTarotUITestFailFirstDeckLoad"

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
