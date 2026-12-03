import XCTest

/// The tracer's end-to-end path: launch on Draw, draw a card, swipe to the
/// Journal, and find the same card there.
///
/// It needs no fixed seed: it reads whichever card was drawn and looks for
/// that name in the Journal. The journal is in memory on every launch until
/// Epic 5 adds the SwiftData store.
final class SmokeUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testADrawShowsUpInTheJournal() {
    let app = XCUIApplication()
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    drawButton.tap()

    let revealed = app.staticTexts["draw.revealed"]
    XCTAssertTrue(revealed.waitForExistence(timeout: Self.timeout), "a draw should reveal a card")
    let cardName = revealed.label
    XCTAssertFalse(cardName.isEmpty)
    keepScreenshot(of: app, named: "Draw")

    app.swipeLeft()

    let entry = app.staticTexts.matching(identifier: "journal.entry").firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: Self.timeout), "the Journal should list the draw")
    XCTAssertEqual(entry.label, cardName)
    keepScreenshot(of: app, named: "Journal")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Keeps a screenshot in the test results, pass or fail, so a CI run shows
  /// what each page looked like.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
