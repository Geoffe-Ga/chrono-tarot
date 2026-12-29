import XCTest

/// A launch with reversals on (FR-SET-1, FR-DRAW-4, owner ruling 3 on #29).
///
/// Which way up a card is drawn comes from the system's secure generator
/// alone, and the app has no hook to fix it (QE-8, RNG-1, RNG-6), so this
/// test never depends on a draw coming up reversed. It checks what holds
/// either way: the drawn card reads as upright or reversed; Draw and the
/// Journal each draw the "Reversed" caption exactly when it reads reversed; and
/// the Journal reads the entry exactly as Draw read the card, orientation
/// included. No assertion is skipped on either
/// outcome. That a draw with reversals on does come up reversed, and is
/// shown and saved so, is proved by the package's seeded tests
/// (`DrawSettingsTests`); how the Journal shows a reversed entry is proved
/// on every run by `JournalReversedUITests`, on fixed entries; and that Settings
/// shows a setting pinned on as on, by `AppGroupUITests`.
///
/// It runs at the largest text size, because nothing on its way scrolls, so
/// the words that must show there are checked with no gesture more: Draw opens
/// on the orb and the beginning of its words, and "Reversed" is one whole word
/// (A11Y-2, A11Y-4, re: #58).
final class ReversalsOnUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testADrawWithReversalsOnIsRecordedInTheOrientationItWasDrawn() throws {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.inMemoryJournal + Self.reversalsOn + Self.largestText
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")
    checkDrawOpensOnItsFirstWords(app)

    drawButton.tap()
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "a draw should reveal a card")
    XCTAssertTrue(app.buttons["draw.info"].waitForExistence(timeout: Self.timeout), "quick reveal shows the card")

    // The card reads to VoiceOver as its name, its orientation and its deck.
    let cardLabel = card.label
    let fields = cardLabel.components(separatedBy: ", ")
    XCTAssertEqual(fields.count, 3, "the card should read as name, orientation, deck: \(cardLabel)")
    let orientation = try XCTUnwrap(fields.dropFirst().first, "the card's label should name its orientation")
    XCTAssertTrue(["Upright", "Reversed"].contains(orientation), "the orientation should be named: \(cardLabel)")
    let reversed = orientation == "Reversed"
    checkTheCaption(app, reversed: reversed)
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

  /// The system's largest accessibility text size, for one launch.
  private static let largestText = [
    "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
  ]

  /// The height, in points, of a line of the deck's name at that size.
  private static let lineOfLargestText: CGFloat = 24

  /// Every setting pinned off and every list empty except reversals, which
  /// is on for the launch (QE-8), and quick reveal, so the card shows at once
  /// and needs no tap to skip its turn, which `SmokeUITests` tests.
  @MainActor
  private static var reversalsOn: [String] {
    XCUIApplication.settingsOff(turningOn: "reversals", "quickReveal")
  }

  /// On the 40 mm watch the page scrolls at this size. It opened on the end of
  /// the words, with the deck's name scrolled away behind the gear's row, so
  /// the name must start below the gear (re: #58).
  @MainActor
  private func checkDrawOpensOnItsFirstWords(_ app: XCUIApplication) {
    let name = app.staticTexts["draw.deckName"].frame
    let gear = app.buttons["draw.settings"].firstMatch.frame
    XCTAssertTrue(
      name.minY >= gear.maxY && name.minY + Self.lineOfLargestText <= app.frame.maxY,
      "Draw should open with its first words on screen: \(name), gear \(gear), screen \(app.frame)",
    )
    keepScreenshot(of: app, named: "Draw, the largest text size")
  }

  /// The "Reversed" caption is drawn exactly when the card lies reversed,
  /// whichever way this draw came up, and is one word on one line. XCUITest
  /// lists it although it is hidden from VoiceOver.
  @MainActor
  private func checkTheCaption(_ app: XCUIApplication, reversed: Bool) {
    let caption = app.staticTexts["draw.reversed"].frameIfPresent
    XCTAssertEqual(caption != nil, reversed, "Draw should show the caption exactly when the card reads as reversed")
    XCTAssertTrue(caption.map { $0.width > $0.height } ?? true, "it should be one line: \(String(describing: caption))")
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
