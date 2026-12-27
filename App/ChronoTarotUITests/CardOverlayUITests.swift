import XCTest

/// What is written over the revealed card never stands between the wearer
/// and the card (#121): a tap on the swipe hint opens the card's detail, as
/// a tap on the card does, and a swipe that starts on it puts the card away.
///
/// It launches with `-ChronoTarotUITestHoldReveal`, as `SmokeUITests` does,
/// so the card waits face down until a tap skips its turn, with every
/// setting off, so the swipe hint shows on the first card, and with the
/// journal in memory, so it counts only its own draws.
final class CardOverlayUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testTheSwipeHintPassesTapsAndSwipesThroughToTheCard() {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestHoldReveal"] + XCUIApplication.inMemoryJournal
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    XCTAssertTrue(drawButton.isHittable, "Draw should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")

    drawButton.tap()
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "a draw should show the card turning over")
    card.tap()
    let info = app.buttons["draw.info"]
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "a tap should skip to the revealed card")
    let hint = app.staticTexts["draw.swipeHint"]
    XCTAssertTrue(hint.exists, "the first revealed card should say how to draw again")

    // A tap on the hint reaches the card, which opens its detail.
    hint.tap()
    let title = app.staticTexts["draw.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "a tap on the swipe hint should open card detail")
    keepScreenshot(of: app, named: "Card detail, from a tap on the swipe hint")
    app.buttons["draw.detail.done"].tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: Self.timeout), "Done should close card detail")
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "Done should return to the revealed card")

    // A swipe up that starts on the hint reaches the card, which goes away.
    hint.swipeUp()
    XCTAssertTrue(card.waitForNonExistence(timeout: Self.timeout), "a swipe on the hint should put the card away")
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the draw control should come back")

    // The taps reached the card and nothing under it: Double Tap's
    // draw-again sits beneath the card, and had it taken a tap the journal
    // would hold a second draw. Counted in the journal, not by the card's
    // name, which a second draw could turn up again (re: #146).
    app.swipeLeft()
    let entries = app.staticTexts.matching(identifier: "journal.entry")
    XCTAssertTrue(entries.firstMatch.waitForExistence(timeout: Self.timeout), "the Journal should list the draw")
    XCTAssertEqual(entries.count, 1, "a tap or a swipe on the swipe hint must not draw again")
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
