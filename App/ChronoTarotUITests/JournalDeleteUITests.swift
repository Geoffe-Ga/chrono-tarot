import XCTest

/// Deleting from the Journal (FR-JRN-5, FR-JRN-8, re: #41), and the note
/// editor opening from an entry's detail (FR-JRN-4, re: #40): a swipe
/// deletes a row with no confirmation, an entry's detail deletes it after
/// one and returns to the list, and the last delete leaves the empty state.
///
/// It launches with `-ChronoTarotUITestReversedJournalEntry`, which Debug
/// builds answer with a journal in memory that already holds two entries
/// (QE-8). Typing on the watch goes through the system's input sheet, so
/// the editor is opened and closed here, and what it saves is tested in the
/// package.
final class JournalDeleteUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testEntriesDeleteBySwipeAndFromDetailUntilTheJournalIsEmpty() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.openOn(.journal) + XCUIApplication.reversedJournalEntry
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let rows = app.collectionViews["journal.page"].cells
    let first = rows.element(boundBy: 0)
    XCTAssertTrue(first.waitForExistence(timeout: Self.timeout), "the Journal should list the pre-filled entries")
    XCTAssertTrue(first.waitUntilHittable(timeout: Self.timeout), "the app should open on the Journal")
    // No gesture the test depends on may be the simulator's first (#87).
    app.spendFirstTouch(atHeight: XCUIApplication.statusBarHeight)
    XCTAssertTrue(first.isHittable, "the first-touch tap should leave the Journal's list on screen")

    swipeDeleteNewest(rows, in: app)
    let remaining = rows.element(boundBy: 0)
    XCTAssertTrue(remaining.waitForExistence(timeout: Self.timeout), "the upright entry should remain")
    remaining.tap()
    let title = app.staticTexts["journal.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "tapping the row should open the entry's detail")
    openAndCancelTheEditor(in: app, returningTo: title)
    deleteFromDetail(in: app, closing: title)
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// How many swipes up a control below the fold may take to reach.
  private static let swipesToReach = 6

  /// What VoiceOver reads for the reversed pre-filled entry, as
  /// `DebugLaunchHooks.reversedJournalFixtures` names it.
  private static let reversedLabel = "The Fool, Reversed, Development Deck"

  /// A swipe deletes the newest row, the reversed entry, at once
  /// (FR-JRN-5).
  @MainActor
  private func swipeDeleteNewest(_ rows: XCUIElementQuery, in app: XCUIApplication) {
    let newest = rows.element(boundBy: 0)
    XCTAssertTrue(newest.waitForExistence(timeout: Self.timeout), "the Journal should list the pre-filled entries")
    XCTAssertEqual(newest.label, Self.reversedLabel, "the newest row should be the reversed entry")
    newest.swipeLeft()
    // A swipe action's identifier may not reach XCUITest on every runtime,
    // so its English title finds it too.
    let swipeDelete = app.buttons
      .matching(NSPredicate(format: "identifier == %@ OR label == %@", "journal.swipeDelete", "Delete"))
      .firstMatch
    XCTAssertTrue(swipeDelete.waitForExistence(timeout: Self.timeout), "a swipe should offer Delete")
    swipeDelete.tap()
    let reversedRow = rows.matching(NSPredicate(format: "label == %@", Self.reversedLabel)).firstMatch
    XCTAssertTrue(reversedRow.waitForNonExistence(timeout: Self.timeout), "the swiped row should leave the list")
    keepScreenshot(of: app, named: "Journal, after a swipe delete")
  }

  /// Add Note opens the editor over detail, and Cancel returns to it
  /// (FR-JRN-4).
  @MainActor
  private func openAndCancelTheEditor(in app: XCUIApplication, returningTo title: XCUIElement) {
    let noteAction = app.buttons["journal.detail.noteAction"]
    reach(noteAction, in: app)
    noteAction.tap()
    let field = app.descendants(matching: .any)["note.field"]
    XCTAssertTrue(field.waitForExistence(timeout: Self.timeout), "Add Note should open the note editor")
    keepScreenshot(of: app, named: "Note editor")
    let cancel = app.buttons["note.cancel"]
    reach(cancel, in: app)
    cancel.tap()
    XCTAssertTrue(field.waitForNonExistence(timeout: Self.timeout), "Cancel should close the editor")
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "Cancel should return to the entry's detail")
  }

  /// Detail deletes its entry after a confirmation and returns to the list,
  /// now empty (FR-JRN-8).
  @MainActor
  private func deleteFromDetail(in app: XCUIApplication, closing title: XCUIElement) {
    let delete = app.buttons["journal.detail.delete"]
    reach(delete, in: app)
    delete.tap()
    // watchOS shows the dialog as a system sheet, which drops its buttons'
    // identifiers, so its Delete is found by its English title. Detail's own
    // button reads Delete Entry, so the title names only the dialog's.
    let confirm = app.buttons["Delete"]
    XCTAssertTrue(confirm.waitForExistence(timeout: Self.timeout), "a delete from detail should ask first")
    confirm.tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: Self.timeout), "the deleted entry's detail should close")
    let empty = app.descendants(matching: .any)["journal.empty"]
    XCTAssertTrue(empty.waitForExistence(timeout: Self.timeout), "the last delete should leave the empty state")
    keepScreenshot(of: app, named: "Journal, empty after deleting")
  }

  /// Scrolls up until `element` is on screen and hittable, failing if it
  /// never is.
  @MainActor
  private func reach(_ element: XCUIElement, in app: XCUIApplication) {
    XCTAssertTrue(element.waitForExistence(timeout: Self.timeout), "\(element) should exist")
    var swipes = 0
    while !element.isHittable, swipes < Self.swipesToReach {
      app.swipeUp()
      swipes += 1
    }
    XCTAssertTrue(element.isHittable, "\(element) should come on screen")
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
