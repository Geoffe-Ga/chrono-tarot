import XCTest

/// Choosing entries in the Journal (FR-JRN-6, re: #279): Select is in view as
/// the Journal opens, the bar at the foot chooses every entry and says so to
/// VoiceOver, and neither the last row nor Delete All ends up under it.
///
/// It launches on the two entries `JournalDeleteUITests` uses, which with Delete
/// All are more than a screen of any watch. What is chosen, and deleted, in a
/// journal longer than a page is tested in the package.
final class JournalSelectUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testSelectAllChoosesEveryEntryAndTheEndOfTheListClearsTheBar() throws {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.openOn(.journal) + XCUIApplication.reversedJournalEntry
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let select = app.buttons["journal.select"].firstMatch
    XCTAssertTrue(select.waitUntilHittable(timeout: Self.timeout), "Select should be in view as the Journal opens")
    XCTAssertEqual(select.label, "Select")
    // No gesture the test depends on may be the simulator's first (#87).
    app.spendFirstTouch()
    XCTAssertTrue(select.isHittable, "the first-touch tap should not start choosing")
    select.tap()

    let all = app.buttons["journal.selectAll"].firstMatch
    let delete = app.buttons["journal.deleteSelected"].firstMatch
    XCTAssertTrue(all.waitUntilHittable(timeout: Self.timeout), "Select should bring the bar")
    XCTAssertEqual(all.label, "Select All")
    XCTAssertFalse(delete.isEnabled, "nothing is chosen yet")
    all.tap()
    let changed = all.wait(for: \.label, toEqual: "Deselect All", timeout: Self.timeout)
    XCTAssertTrue(changed, "every entry should be chosen")
    XCTAssertEqual(delete.label, "Delete 2 Entries")
    XCTAssertTrue(delete.isEnabled)
    try audit(app, "Journal, choosing", showing: all)

    let deleteAll = app.buttons["journal.deleteAll"].firstMatch
    app.reach(deleteAll, above: all)
    // The older entry. The newer one's row has scrolled away by now.
    let last = app.collectionViews["journal.page"].cells["The Fool, Upright, Development Deck"]
    XCTAssertLessThanOrEqual(last.frame.maxY, all.frame.minY, "the last row should clear the bar")
    try audit(app, "Journal, choosing, its foot")

    let done = app.buttons["journal.selectDone"].firstMatch
    XCTAssertEqual(done.label, "Done")
    done.tap()
    XCTAssertTrue(all.waitForNonExistence(timeout: Self.timeout), "Done should take the bar away")
    XCTAssertTrue(select.waitUntilHittable(timeout: Self.timeout), "and bring Select back")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10
}
