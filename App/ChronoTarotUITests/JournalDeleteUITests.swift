import XCTest

/// An entry's detail (FR-JRN-3), the note editor opening from it (FR-JRN-4,
/// re: #40), and deleting from the Journal (FR-JRN-5, FR-JRN-8, re: #41): a
/// reversed entry's detail reads as it was drawn and deletes it after a
/// confirmation, returning to the list; a swipe deletes a row with no
/// confirmation; and the last delete leaves the empty state. Each screen on the
/// way is audited (`audit(_:_:showing:)`).
///
/// It launches with `-ChronoTarotUITestReversedJournalEntry`, which Debug
/// builds answer with a journal in memory that already holds The Fool from
/// the Development Deck, drawn upright and then reversed, so the newest entry is
/// reversed without seeding a draw (QE-8). Typing on the watch goes through the
/// system's input sheet, so the editor is opened and closed here, and what it
/// saves is tested in the package.
///
/// The "Reversed" caption under the name in detail is hidden from VoiceOver,
/// because the name's label already says it. XCUITest still lists a hidden
/// element, so it cannot prove the caption hidden; the heading's label is what
/// VoiceOver reads, once, and the package's tests pin that the caption is not
/// spoken.
final class JournalDeleteUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testEntriesOpenAndDeleteFromDetailAndBySwipeUntilTheJournalIsEmpty() throws {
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
    app.spendFirstTouch()
    XCTAssertTrue(newest.isHittable, "the first-touch tap should leave the Journal's list on screen")
    try audit(app, "Journal")

    XCTAssertEqual(newest.label, Self.reversedLabel, "the newest row should be the reversed entry")
    newest.tap()
    let title = app.staticTexts["journal.detail.title"]
    try checkTheDetail(in: app, titled: title)
    try openAndCancelTheEditor(in: app, returningTo: title)
    try deleteFromDetail(in: app, closing: title)
    try swipeDeleteTheLast(of: rows, in: app)
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// What VoiceOver reads for the pre-filled entries, as
  /// `DebugLaunchHooks.reversedJournalFixtures` names them.
  private static let reversedLabel = "The Fool, Reversed, Development Deck"
  private static let uprightLabel = "The Fool, Upright, Development Deck"

  /// The reversed pre-filled entry's meaning, saved with it.
  private static let reversedMeaning = "Recklessness, hesitation, a leap not yet taken."

  /// The reversed entry's detail reads as its name, "Reversed" and its deck,
  /// over the date and the meaning as it was when drawn (FR-JRN-3, owner ruling
  /// 3 on #29).
  @MainActor
  private func checkTheDetail(in app: XCUIApplication, titled title: XCUIElement) throws {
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
    try audit(app, "Journal, an entry", showing: title)
  }

  /// Add Note opens the editor over detail, and Cancel returns to it
  /// (FR-JRN-4).
  @MainActor
  private func openAndCancelTheEditor(in app: XCUIApplication, returningTo title: XCUIElement) throws {
    app.scrollAndTap(app.buttons["journal.detail.noteAction"])
    let field = app.descendants(matching: .any)["note.field"]
    XCTAssertTrue(field.waitForExistence(timeout: Self.timeout), "Add Note should open the note editor")
    let cancel = app.buttons["note.cancel"]
    app.reach(cancel, whole: true)
    try audit(app, "Note editor, its foot")
    app.tapBelowBar(cancel)
    XCTAssertTrue(field.waitForNonExistence(timeout: Self.timeout), "Cancel should close the editor")
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "Cancel should return to the entry's detail")
  }

  /// Detail deletes its entry after a confirmation and returns to the list,
  /// which holds the other one (FR-JRN-8).
  @MainActor
  private func deleteFromDetail(in app: XCUIApplication, closing title: XCUIElement) throws {
    let delete = app.buttons["journal.detail.delete"]
    app.reach(delete, whole: true)
    try audit(app, "Journal, an entry's foot")
    app.tapBelowBar(delete)
    // watchOS shows the dialog as a system sheet, which drops its buttons'
    // identifiers, so its Delete is found by its English title. Detail's own
    // button reads Delete Entry, so the title names only the dialog's.
    let confirm = app.buttons["Delete"]
    XCTAssertTrue(confirm.waitForExistence(timeout: Self.timeout), "a delete from detail should ask first")
    try audit(app, "Journal, the delete question", showing: confirm)
    confirm.tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: Self.timeout), "the deleted entry's detail should close")
  }

  /// A swipe deletes the one row left, the upright entry, at once (FR-JRN-5),
  /// and leaves the empty state.
  @MainActor
  private func swipeDeleteTheLast(of rows: XCUIElementQuery, in app: XCUIApplication) throws {
    let last = rows.element(boundBy: 0)
    XCTAssertTrue(last.waitUntilHittable(timeout: Self.timeout), "the upright entry should remain")
    XCTAssertEqual(rows.count, 1, "detail should delete its own entry and no other")
    XCTAssertEqual(last.label, Self.uprightLabel, "the entry left should be the upright one")
    app.reach(app.buttons["journal.select"].firstMatch, whole: true)
    try audit(app, "Journal, its foot")
    last.swipeLeft()
    // A swipe action's identifier may not reach XCUITest on every runtime,
    // so its English title finds it too.
    let swipeDelete = app.buttons
      .matching(NSPredicate(format: "identifier == %@ OR label == %@", "journal.swipeDelete", "Delete"))
      .firstMatch
    XCTAssertTrue(swipeDelete.waitForExistence(timeout: Self.timeout), "a swipe should offer Delete")
    swipeDelete.tap()
    let empty = app.descendants(matching: .any)["journal.empty"]
    XCTAssertTrue(empty.waitForExistence(timeout: Self.timeout), "the last delete should leave the empty state")
    keepScreenshot(of: app, named: "Journal, empty after deleting")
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
