import XCTest

/// A saved draw's detail (FR-JRN-3, owner ruling 3 on #29): tapping a
/// reversed entry in the Journal opens its detail, whose heading VoiceOver
/// reads as the card's name, "Reversed" and the deck, once, with the date
/// and the meaning as it was when drawn below.
///
/// It launches with `-ChronoTarotUITestReversedJournalEntry`, which Debug
/// builds answer with a journal in memory that already holds The Fool from
/// the Development Deck, drawn upright and then reversed, so the newest
/// entry is reversed without seeding a draw (QE-8).
///
/// The "Reversed" caption under the name is hidden from VoiceOver, because
/// the name's label already says it. XCUITest still lists a hidden element,
/// so it cannot prove the caption hidden; the heading's label is what
/// VoiceOver reads, and the package's tests pin that the caption is not
/// spoken.
final class JournalEntryDetailUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testAReversedEntryOpensItsDetailReadAsNameReversedAndDeck() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.openOn(.journal) + XCUIApplication.reversedJournalEntry
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let rows = app.collectionViews["journal.page"].cells
    let newest = rows.element(boundBy: 0)
    XCTAssertTrue(newest.waitForExistence(timeout: Self.timeout), "the Journal should list the pre-filled entries")
    XCTAssertTrue(newest.waitUntilHittable(timeout: Self.timeout), "the app should open on the Journal")
    // No gesture the test depends on may be the simulator's first (#87).
    app.spendFirstTouch(atHeight: XCUIApplication.statusBarHeight)
    XCTAssertTrue(newest.isHittable, "the first-touch tap should leave the Journal's list on screen")

    XCTAssertEqual(newest.label, Self.reversedLabel, "the newest row should be the reversed entry")
    newest.tap()

    let title = app.staticTexts["journal.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "tapping the row should open the entry's detail")
    XCTAssertEqual(title.label, Self.reversedLabel, "the heading should read name, reversed, deck, once")
    XCTAssertTrue(app.staticTexts["journal.detail.date"].exists, "the detail should show the date of the draw")
    XCTAssertTrue(
      app.descendants(matching: .any)["journal.detail.meaning"].exists,
      "the detail should show the meaning as it was when drawn",
    )
    XCTAssertTrue(
      app.staticTexts[Self.reversedMeaning].exists,
      "the meaning should be the reversed entry's own, as it was when drawn",
    )
    XCTAssertFalse(app.staticTexts["journal.detail.note"].exists, "an entry with no note should show no note")
    keepScreenshot(of: app, named: "Journal entry detail, reversed")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// What VoiceOver reads for the reversed pre-filled entry, as
  /// `DebugLaunchHooks.reversedJournalFixtures` names it.
  private static let reversedLabel = "The Fool, Reversed, Development Deck"

  /// The reversed pre-filled entry's meaning, saved with it.
  private static let reversedMeaning = "Recklessness, hesitation, a leap not yet taken."

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
