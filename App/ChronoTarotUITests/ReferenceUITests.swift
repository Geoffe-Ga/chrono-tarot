import XCTest

/// Reference's tracer path: swipe from Draw to Reference, open a group, and
/// open a card's detail (FR-REF-1 to FR-REF-3).
///
/// Every element is found by an identifier keyed on a position or a group,
/// never by a card's words, so the test holds whichever deck the build
/// bundles (the development pack in Debug, docs/adr/0016). Each page on the way
/// is audited (`audit(_:_:showing:)`).
final class ReferenceUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testOpenACardFromReference() throws {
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
    // checked with `waitUntilHittable` (#89).
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitForExistence(timeout: Self.timeout), "Reference should list the deck's groups")
    XCTAssertTrue(majors.waitUntilHittable(timeout: Self.timeout), "the swipe should reach Reference")
    try audit(app, "Reference, groups")

    majors.tap()
    let fool = app.buttons["reference.card.major.00"]
    XCTAssertTrue(fool.waitForExistence(timeout: Self.timeout), "the Major Arcana should list the Fool")
    try audit(app, "Reference, Major Arcana", showing: fool)

    fool.tap()
    let title = app.staticTexts["reference.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "the Fool should open its detail")
    XCTAssertFalse(title.label.isEmpty, "the card's detail should name it")
    try audit(app, "Reference, a card", showing: title)

    flip(in: app)
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Flips the open card (FR-REF-4): it opens upright with the upright
  /// meaning first, and once flipped the reversed meaning comes first.
  @MainActor
  private func flip(in app: XCUIApplication) {
    // Flip sits in the toolbar, which watchOS hosts in nested wrappers that
    // each take its identifier, all over the one control: the first is it.
    let flip = app.buttons.matching(identifier: "reference.detail.flip").firstMatch
    XCTAssertTrue(flip.waitForExistence(timeout: Self.timeout), "card detail should offer Flip")
    let upright = app.descendants(matching: .any)["reference.detail.meaning.upright"]
    let reversed = app.descendants(matching: .any)["reference.detail.meaning.reversed"]
    XCTAssertTrue(upright.waitForExistence(timeout: Self.timeout), "detail should show the upright meaning")
    XCTAssertTrue(reversed.exists, "detail should show the reversed meaning")
    XCTAssertLessThan(upright.frame.minY, reversed.frame.minY, "a card should open upright, its upright meaning first")

    let before = flip.value as? String
    XCTAssertNotNil(before, "Flip should carry the way the card lies as its value")
    // The tap returns once the app is idle, and the meanings reorder at
    // once: only the art animates.
    flip.tap()
    XCTAssertLessThan(reversed.frame.minY, upright.frame.minY, "once flipped, the reversed meaning should come first")
    XCTAssertNotEqual(flip.value as? String, before, "Flip's value should name the new way the card lies (re: #158)")
    keepScreenshot(of: app, named: "Reference, card detail reversed")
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
