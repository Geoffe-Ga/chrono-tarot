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

    let revealed = app.staticTexts["draw.revealed"]
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.exists, "the first-touch tap should leave the app on Draw")
    XCTAssertFalse(revealed.exists, "the first-touch tap should not draw")

    drawButton.tap()
    guard revealed.waitForExistence(timeout: Self.timeout) else {
      failWithoutReveal(app: app, drawButton: drawButton, revealed: revealed)
      return
    }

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

  /// Fails the test because a tap on Draw revealed no card, and records which
  /// of the two possible causes it was (#87).
  ///
  /// It keeps a screenshot and the whole accessibility hierarchy, then taps
  /// Draw once more. The test has already failed whatever happens next, so
  /// this second tap only tells the causes apart:
  /// - If a card appears now, the first tap never reached the button's action.
  /// - If none does, `requestDraw()` ran but the draw itself never did: the
  ///   model was left drawing, so the second tap changed nothing that
  ///   `.task(id:)` watches.
  @MainActor
  private func failWithoutReveal(app: XCUIApplication, drawButton: XCUIElement, revealed: XCUIElement) {
    keepScreenshot(of: app, named: "Draw, no card after the first tap")
    let hierarchy = app.debugDescription
    let attachment = XCTAttachment(string: hierarchy)
    attachment.name = "Accessibility hierarchy, no card after the first tap"
    attachment.lifetime = .keepAlways
    add(attachment)

    drawButton.tap()
    let cause = revealed.waitForExistence(timeout: Self.timeout)
      ? "A second tap revealed a card, so the first tap never reached the Draw button's action."
      : "A second tap revealed no card either, so requestDraw() ran but the draw task never completed."
    keepScreenshot(of: app, named: "Draw, after the second tap")
    XCTFail("a draw should reveal a card. \(cause)\nAccessibility hierarchy after the first tap:\n\(hierarchy)")
  }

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
