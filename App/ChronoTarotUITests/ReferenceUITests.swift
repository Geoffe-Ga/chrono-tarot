import XCTest

/// Reference's tracer path: swipe from Draw to Reference, open a group, and
/// open a card's detail (FR-REF-1 to FR-REF-3).
///
/// Every element is found by an identifier keyed on a position or a group,
/// never by a card's words, so the test holds whichever deck the build
/// bundles (the development pack in Debug, docs/adr/0016).
final class ReferenceUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testOpenACardFromReference() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")
    XCTAssertFalse(app.buttons["draw.card"].exists, "the first-touch tap should not draw")

    app.swipeRight()
    // `exists` can be true for a neighbouring page, so reaching Reference is
    // checked with `isHittable` (#89).
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitForExistence(timeout: Self.timeout), "Reference should list the deck's groups")
    let onReference = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: majors)
    wait(for: [onReference], timeout: Self.timeout)
    keepScreenshot(of: app, named: "Reference, groups")

    majors.tap()
    let fool = app.buttons["reference.card.major.00"]
    XCTAssertTrue(fool.waitForExistence(timeout: Self.timeout), "the Major Arcana should list the Fool")
    keepScreenshot(of: app, named: "Reference, Major Arcana")

    fool.tap()
    let title = app.staticTexts["reference.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "the Fool should open its detail")
    XCTAssertFalse(title.label.isEmpty, "the card's detail should name it")
    keepScreenshot(of: app, named: "Reference, card detail")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
