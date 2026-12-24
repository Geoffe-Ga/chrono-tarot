import XCTest

/// The journal and the settings live in the App Group (docs/SPEC.md 5,
/// DATA-5, #37), and both behave there as the app needs on the simulator.
///
/// These tests launch without the in-memory journal, so they use the store
/// on disk, which earlier runs may have filled. They look only at the newest
/// entry, which the Journal lists first (FR-JRN-1).
final class AppGroupUITests: XCTestCase {
  // MARK: Internal

  /// A draw is saved to the store in the App Group and is still in the
  /// Journal, newest first, after the app quits and launches again.
  @MainActor
  func testADrawIsStillInTheJournalAfterARelaunch() {
    // Quick reveal on, so the card shows at once and the test waits on no
    // turn; every other setting pinned off.
    let arguments = XCUIApplication.settingsOff(except: "quickReveal") + ["-quickReveal", "YES"]
    let app = XCUIApplication()
    app.launchArguments = arguments
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")

    drawButton.tap()
    XCTAssertTrue(app.buttons["draw.info"].waitForExistence(timeout: Self.timeout), "quick reveal shows the card")
    let cardLabel = app.buttons["draw.card"].label
    XCTAssertFalse(app.staticTexts["draw.notSaved"].exists, "the draw should be saved to the App Group's journal")
    app.terminate()

    app.launchArguments = arguments + XCUIApplication.openOn(.journal)
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let newest = app.staticTexts.matching(identifier: "journal.entry").firstMatch
    XCTAssertTrue(newest.waitForExistence(timeout: Self.timeout), "the Journal should list the draw after a relaunch")
    let row = app.collectionViews["journal.page"].cells.element(boundBy: 0)
    XCTAssertTrue(row.waitUntilHittable(timeout: Self.timeout), "the app should open on the Journal")
    XCTAssertEqual(newest.label, cardLabel, "the newest entry should be the card drawn before the relaunch")
    keepScreenshot(of: app, named: "Journal, after a relaunch")
  }

  /// A UI test pins each setting with `-<key> NO`, which only works if the
  /// App Group's defaults read the argument domain ahead of what they store,
  /// as the standard defaults do (QE-8, re: #126). Here reversals is stored
  /// on in the App Group's defaults, then pinned off: the pin must win.
  @MainActor
  func testAPinnedSettingOverridesOneStoredInTheAppGroup() {
    let unpinned = XCUIApplication.settingsOff(except: "reversals")
    addTeardownBlock {
      // Leave reversals stored off, as the next run expects to find it.
      await MainActor.run { Self.setReversals(on: false, arguments: unpinned) }
    }

    Self.setReversals(on: true, arguments: unpinned)

    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    let reversals = Self.openSettings(app)
    XCTAssertEqual(reversals.value as? String, "0", "the pin should win over reversals stored on in the App Group")
    keepScreenshot(of: app, named: "Settings, reversals pinned off over a stored on")
    app.terminate()
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Launches with `arguments`, opens Settings, and returns the reversals
  /// toggle.
  @MainActor
  private static func openSettings(_ app: XCUIApplication) -> XCUIElement {
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    let reversals = app.switches["settings.reversals"].firstMatch
    XCTAssertTrue(reversals.waitForExistence(timeout: timeout), "the gear should open Settings")
    return reversals
  }

  /// Launches with reversals unpinned and stores it `on` through Settings.
  @MainActor
  private static func setReversals(on: Bool, arguments: [String]) {
    let app = XCUIApplication()
    app.launchArguments = arguments
    app.launch()
    let reversals = openSettings(app)
    let wanted = on ? "1" : "0"
    if reversals.value as? String != wanted {
      reversals.tap()
    }
    let stored = NSPredicate(format: "value == %@", wanted)
    let expectation = XCTNSPredicateExpectation(predicate: stored, object: reversals)
    XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: timeout), .completed, "reversals should read \(wanted)")
    app.terminate()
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
