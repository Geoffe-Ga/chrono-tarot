import XCTest

/// The wearer is told once that the deck they chose is gone (IAP-4,
/// docs/adr/0039).
///
/// A Debug build's wearer owns no premium deck, so choosing one by the
/// setting's launch argument is a deck lost, with no hook of its own.
final class LostDeckUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testALostDeckIsToldOnceAndNotAgainAfterARelaunch() {
    let app = XCUIApplication()
    launch(app, arguments: XCUIApplication.settingsOff(except: "activeDeck"))
    let done = app.buttons["OK"].firstMatch
    XCTAssertTrue(done.waitForExistence(timeout: Self.timeout), "the app should tell of the deck lost at launch")
    XCTAssertTrue(app.staticTexts["Deck no longer available"].exists)
    // By its label: a query by identifier takes 128 characters at most.
    let words = app.staticTexts.matching(NSPredicate(format: "label == %@", Self.message)).firstMatch
    XCTAssertTrue(words.exists, "it should name both decks")
    keepScreenshot(of: app, named: "Lost deck, the notice")
    app.spendFirstTouch()
    app.reach(done, whole: true)
    keepScreenshot(of: app, named: "Lost deck, the notice's end")
    done.tap()
    XCTAssertTrue(done.waitForNonExistence(timeout: Self.timeout), "OK should close it")

    app.buttons["draw.settings"].firstMatch.tap()
    let row = app.buttons["decks.premium-test"].firstMatch
    app.reach(row)
    XCTAssertTrue(row.label.contains("Not owned"), "Settings should list the deck as not owned: \(row.label)")
    app.terminate()

    // What was told is read from where the app saved it.
    launch(app, arguments: XCUIApplication.settingsOff(except: "activeDeck", "toldLostDecks"))
    let draw = app.buttons["draw.button"].firstMatch
    XCTAssertTrue(draw.waitUntilHittable(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    let close = app.buttons["Close"].firstMatch
    XCTAssertTrue(close.waitUntilHittable(timeout: Self.timeout), "the gear should open Settings")
    close.tap()
    // A notice still waiting would come as Settings closed, over the button.
    XCTAssertTrue(close.waitForNonExistence(timeout: Self.timeout), "Settings should close")
    draw.tap()
    XCTAssertTrue(app.buttons["draw.info"].waitForExistence(timeout: Self.timeout), "nothing should cover Draw")
    XCTAssertFalse(done.exists, "the same loss should not be told again")
    keepScreenshot(of: app, named: "Lost deck, a draw after a relaunch")
    app.terminate()
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The decks' names are from the manifests under DevelopmentDecks/.
  private static let message = """
  Premium Test Deck is no longer available. Draw and Reference now use Development Deck. \
  If you bought it, use Restore Purchases in Settings.
  """

  /// Launches with the premium deck chosen, and with `arguments`.
  @MainActor
  private func launch(_ app: XCUIApplication, arguments: [String]) {
    app.launchArguments = arguments + ["-activeDeck", "premium-test"] + XCUIApplication.inMemoryJournal
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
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
