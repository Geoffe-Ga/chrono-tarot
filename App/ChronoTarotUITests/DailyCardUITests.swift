import XCTest

/// The card of the day's control can be tapped beside the gear, on every
/// watch, and draws a stamped card that the Journal lists as the card of the
/// day (FR-DAY-1, FR-DAY-4, docs/adr/0032).
///
/// Everything else about the card of the day, such as which day it belongs
/// to, is proved in ChronoTarotKit's tests on fixed dates. This test compares
/// no dates, so it does not depend on when it runs.
final class DailyCardUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testTheInvitationDrawsAStampedCardTheJournalKeeps() {
    let app = XCUIApplication()
    // Quick reveal on, so the card shows at once and needs no tap to skip its
    // turn, which `SmokeUITests` tests.
    app.launchArguments = XCUIApplication.inMemoryJournal + XCUIApplication.settingsOff(turningOn: "quickReveal")
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let invitation = app.buttons.matching(NSPredicate(format: "label == %@", "Draw today's card")).firstMatch
    XCTAssertTrue(invitation.waitUntilHittable(timeout: Self.timeout), "Draw should invite the card of the day")
    app.spendFirstTouch()
    XCTAssertTrue(invitation.isHittable, "the first-touch tap should leave the invitation on screen")
    XCTAssertGreaterThan(
      invitation.frame.width,
      Self.symbolAlone,
      "at the default text size the invitation should show its words, on every watch",
    )
    XCTAssertTrue(app.buttons["draw.settings"].isHittable, "the gear should stay beside it")
    XCTAssertTrue(app.buttons["draw.button"].isHittable, "the orb should stay under it")
    XCTAssertFalse(app.buttons["draw.card"].exists, "nothing is drawn until the wearer asks (FR-DAY-3)")
    keepScreenshot(of: app, named: "Draw, inviting the card of the day")

    invitation.tap()
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "the invitation should draw a card")
    XCTAssertTrue(app.buttons["draw.info"].waitForExistence(timeout: Self.timeout), "quick reveal shows the card")
    let label = card.label
    XCTAssertTrue(label.contains(", card of the day, "), "the card should be read with its stamp: \(label)")
    keepScreenshot(of: app, named: "Card of the day, revealed")

    app.swipeLeft()
    let entry = app.staticTexts.matching(identifier: "journal.entry").firstMatch
    XCTAssertTrue(entry.waitUntilHittable(timeout: Self.timeout), "the Journal should list the card of the day")
    XCTAssertEqual(entry.label, label, "the entry should be read as the card was, stamp and all")
    keepScreenshot(of: app, named: "Journal, with the card of the day")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The control's width, in points, when its symbol stands alone.
  private static let symbolAlone: CGFloat = 44

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
