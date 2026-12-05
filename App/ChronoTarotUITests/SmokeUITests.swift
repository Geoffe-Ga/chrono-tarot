import XCTest

/// The tracer's end-to-end path: launch on Draw, draw a card, open its detail,
/// close it, swipe to the Journal, and find the same card there.
///
/// It needs no fixed seed: it reads whichever card was drawn from its detail
/// and looks for that name in the Journal. The journal is in memory on every launch until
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

    // `exists` stays true while Draw is on a neighbouring page, so the spent
    // tap is checked with `isHittable`: Draw must be on screen and tappable
    // before it and still after it, or a regression could hide behind it (#89).
    let revealed = app.buttons["draw.card"]
    XCTAssertTrue(drawButton.isHittable, "Draw should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")
    XCTAssertFalse(revealed.exists, "the first-touch tap should not draw")

    drawButton.tap()
    guard revealed.waitForExistence(timeout: Self.timeout) else {
      failWithoutReveal(app: app, drawButton: drawButton, revealed: revealed)
      return
    }

    // The reveal ends by itself; the info button appears once it has.
    let info = app.buttons["draw.info"]
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "the revealed card should offer its info button")
    let cardLabel = revealed.label
    keepScreenshot(of: app, named: "Draw, revealed")

    // A tap on the revealed card opens its detail.
    revealed.tap()
    let title = app.staticTexts["draw.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "a tap on the revealed card should open its detail")
    let cardName = title.label
    XCTAssertFalse(cardName.isEmpty)
    XCTAssertTrue(cardLabel.hasPrefix(cardName), "the card's label should start with its name: \(cardLabel)")
    XCTAssertFalse(app.buttons["draw.detail.note"].isEnabled, "notes arrive with #40")
    keepScreenshot(of: app, named: "Card detail")

    // Done returns to the revealed card.
    app.buttons["draw.detail.done"].tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: Self.timeout), "Done should close card detail")
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "Done should return to the revealed card")

    app.swipeLeft()

    let entry = app.staticTexts.matching(identifier: "journal.entry").firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: Self.timeout), "the Journal should list the draw")
    XCTAssertEqual(entry.label, cardName)
    keepScreenshot(of: app, named: "Journal")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Fails the test because a tap on Draw revealed no card, and records what
  /// a second tap shows about the cause (#87).
  ///
  /// It keeps a screenshot and the whole accessibility hierarchy, then taps
  /// Draw once more. The test has already failed whatever happens next, so
  /// this second tap only narrows the cause:
  /// - If a card appears now, the first tap never reached the button's action.
  /// - If none does, either the draw is stuck (`requestDraw()` ran but the
  ///   draw itself never did, so the second tap changed nothing that
  ///   `.task(id:)` watches) or neither tap was delivered, for example because
  ///   Draw was not hittable. The hierarchy and screenshots tell those apart.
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
      : "No card after two taps: draw stuck, or taps not delivered. Check the hierarchy for a hittable Draw button."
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
