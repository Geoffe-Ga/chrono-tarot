import XCTest

/// A launch with reversals on (FR-SET-1, FR-DRAW-4, owner ruling 3 on #29).
///
/// Which way up a card is drawn comes from the system's secure generator
/// alone, and the app has no hook to fix it (QE-8, RNG-1, RNG-6), so these
/// tests never depend on a draw coming up reversed. They check what holds
/// either way: Settings shows reversals on; the drawn card reads as upright
/// or reversed; Draw and the Journal each draw the "Reversed" caption exactly
/// when it reads reversed; and the Journal reads the entry exactly as Draw
/// read the card, orientation included. No assertion is skipped on either
/// outcome. That a draw with reversals on does come up reversed, and is
/// shown and saved so, is proved by the package's seeded tests
/// (`DrawSettingsTests`); how the Journal shows a reversed entry is proved
/// on every run by `JournalReversedUITests`, on fixed entries.
final class ReversalsOnUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testSettingsShowsReversalsOn() {
    let app = XCUIApplication()
    app.launchArguments = Self.reversalsOn
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")

    app.buttons["draw.settings"].firstMatch.tap()
    let reversals = app.switches["settings.reversals"].firstMatch
    XCTAssertTrue(reversals.waitForExistence(timeout: Self.timeout), "the gear should open Settings")
    XCTAssertEqual(reversals.value as? String, "1", "the toggle should show reversals as on for this launch")
    XCTAssertEqual(
      app.switches["settings.quickReveal"].firstMatch.value as? String,
      "0",
      "every other setting should stay pinned off",
    )
    keepScreenshot(of: app, named: "Settings, reversals on")
  }

  @MainActor
  func testADrawWithReversalsOnIsRecordedInTheOrientationItWasDrawn() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestHoldReveal"] + XCUIApplication.inMemoryJournal + Self.reversalsOn
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")

    drawButton.tap()
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "a draw should reveal a card")
    // The turn is held until it is skipped; a tap skips to the revealed card.
    card.tap()
    XCTAssertTrue(app.buttons["draw.info"].waitForExistence(timeout: Self.timeout), "a tap should skip the turn")

    // The card reads to VoiceOver as its name, its orientation and its deck.
    let cardLabel = card.label
    let fields = cardLabel.components(separatedBy: ", ")
    XCTAssertEqual(fields.count, 3, "the card should read as name, orientation, deck: \(cardLabel)")
    let orientation = try XCTUnwrap(fields.dropFirst().first, "the card's label should name its orientation")
    XCTAssertTrue(["Upright", "Reversed"].contains(orientation), "the orientation should be named: \(cardLabel)")
    let reversed = orientation == "Reversed"
    // The "Reversed" caption is drawn exactly when the card lies reversed,
    // whichever way this draw came up. XCUITest lists it although it is
    // hidden from VoiceOver.
    XCTAssertEqual(
      app.staticTexts["draw.reversed"].exists,
      reversed,
      "Draw should show the caption exactly when the card reads as reversed: \(cardLabel)",
    )
    keepScreenshot(of: app, named: "Draw, reversals on, \(orientation)")

    app.swipeLeft()
    let entry = app.staticTexts.matching(identifier: "journal.entry").firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: Self.timeout), "the Journal should list the draw")
    XCTAssertEqual(entry.label, cardLabel, "the entry should read as the drawn card did, orientation and all")
    XCTAssertEqual(
      app.staticTexts["journal.reversed"].exists,
      reversed,
      "the Journal should show the caption exactly when the entry was drawn reversed: \(entry.label)",
    )
    // VoiceOver reads the row's cell, which hears the orientation once.
    XCTAssertEqual(app.collectionViews["journal.page"].cells.firstMatch.label, cardLabel)
    keepScreenshot(of: app, named: "Journal, reversals on, \(orientation)")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Every setting pinned off and every list empty except reversals, which
  /// is on for the launch (QE-8).
  @MainActor
  private static var reversalsOn: [String] {
    XCUIApplication.settingsOff(turningOn: "reversals")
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
