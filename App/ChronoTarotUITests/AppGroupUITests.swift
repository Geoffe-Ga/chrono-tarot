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

  /// The gear opens Settings with its two toggles, reversals and quick reveal
  /// (FR-SET-1), and a UI test's pins win there over what is stored.
  ///
  /// A UI test pins each setting with `-<key> NO`, or turns it on with
  /// `-<key> YES`, which only works if the App Group's defaults read the
  /// argument domain ahead of what they store, as the standard defaults do
  /// (QE-8, re: #126). Here reversals is turned over, so the App Group's
  /// defaults store the new value, and the next launch pins the old one. Quick
  /// reveal, which no UI test stores, is turned on. Each pin must win.
  ///
  /// Reversals is left as it was turned, on or off, which no other test reads,
  /// since each pins it. The next run turns it over again, so a simulator used
  /// before still tests the toggle.
  @MainActor
  func testTheGearOpensSettingsWherePinsWinOverWhatIsStored() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff(except: "reversals")
    app.launch()
    let stored = openSettings(app)
    XCTAssertEqual(stored.quickReveal.value as? String, "0", "quick reveal should show as pinned off")
    let old = stored.reversals.value as? String
    XCTAssertTrue(old == "0" || old == "1", "reversals should show on or off: \(old ?? "nothing")")
    let new = old == "1" ? "0" : "1"
    stored.reversals.tap()
    let showsNew = NSPredicate(format: "value == %@", new)
    let isTurned = XCTNSPredicateExpectation(predicate: showsNew, object: stored.reversals)
    XCTAssertEqual(XCTWaiter.wait(for: [isTurned], timeout: Self.timeout), .completed, "a tap should turn it over")
    keepScreenshot(of: app, named: "Settings, reversals turned over")
    app.terminate()

    app.launchArguments = old == "1"
      ? XCUIApplication.settingsOff(turningOn: "quickReveal", "reversals")
      : XCUIApplication.settingsOff(turningOn: "quickReveal")
    app.launch()
    let pinned = openSettings(app)
    XCTAssertEqual(pinned.reversals.value as? String, old, "the pin should win over the opposite, stored")
    XCTAssertEqual(pinned.quickReveal.value as? String, "1", "a setting turned on for the launch should show as on")
    keepScreenshot(of: app, named: "Settings, reversals pinned to the opposite of what is stored")
    app.terminate()
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Opens Settings from the gear, and returns its two toggles once they show
  /// what is stored: they are disabled until then, and read off.
  @MainActor
  private func openSettings(_ app: XCUIApplication) -> (reversals: XCUIElement, quickReveal: XCUIElement) {
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let gear = app.buttons["draw.settings"].firstMatch
    XCTAssertTrue(gear.waitUntilHittable(timeout: Self.timeout), "the app should open on Draw, with its gear")
    app.spendFirstTouch()
    XCTAssertTrue(gear.isHittable, "the first-touch tap should leave Draw on screen")
    gear.tap()
    let reversals = app.switches["settings.reversals"].firstMatch
    XCTAssertTrue(reversals.waitForExistence(timeout: Self.timeout), "the gear should open Settings")
    let isLoaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: reversals)
    XCTAssertEqual(XCTWaiter.wait(for: [isLoaded], timeout: Self.timeout), .completed, "the toggles should load")
    let quickReveal = app.switches["settings.quickReveal"].firstMatch
    XCTAssertTrue(quickReveal.exists, "Settings should offer quick reveal")
    return (reversals, quickReveal)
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
