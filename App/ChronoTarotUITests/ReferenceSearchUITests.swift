import XCTest

/// Reference's search (FR-REF-5): from Reference, type a numeral into the
/// search field, and open the card it finds.
///
/// The query is a numeral, "XVI", and the result is found by its position's
/// identifier, never by a card's words, so the test holds whichever deck the
/// build bundles (the development pack in Debug, docs/adr/0016), as long as
/// the deck prints the standard numeral on The Tower.
final class ReferenceSearchUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testSearchFindsACardByItsNumeral() {
    XCTAssertTrue(
      XCUIApplication.startTextInputService(timeout: Self.timeout),
      "the system's keyboard process should start",
    )
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.openOn(.reference) + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    // `exists` can be true for a neighbouring page, so reaching Reference is
    // checked with `isHittable` (#89).
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitForExistence(timeout: Self.timeout), "Reference should list the deck's groups")
    let onReference = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: majors)
    wait(for: [onReference], timeout: Self.timeout)
    app.spendFirstTouch(atHeight: XCUIApplication.statusBarHeight)
    XCTAssertTrue(majors.isHittable, "the first-touch tap should leave Reference's groups on screen")

    // watchOS tucks the search field above the list until the list is pulled
    // down. It shows as a text field, not a search field.
    app.collectionViews["reference.groups"].swipeDown()
    let field = app.textFields.firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: Self.timeout), "Reference should offer a search field")
    // The field exists while it is still tucked under the title, where a tap
    // lands on the title, not the field, and no keyboard opens: wait until it
    // is on screen (#89).
    let fieldShown = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: field)
    wait(for: [fieldShown], timeout: Self.timeout)
    field.tap()
    let input = Self.textInput(of: app)
    XCTAssertTrue(input.waitForExistence(timeout: Self.timeout), "tapping the search field should open the text input")
    // The system's text input opens over the app, full-screen and modal, and
    // hands the query to the field only when Search commits it.
    app.typeText("XVI")
    let search = app.buttons["Search"]
    XCTAssertTrue(search.waitForExistence(timeout: Self.timeout), "the text input should offer Search")
    search.tap()
    XCTAssertTrue(
      input.waitForNonExistence(timeout: Self.timeout),
      "Search was not pressed: the text input is still open",
    )

    let tower = app.buttons["reference.search.result.major.16"]
    XCTAssertTrue(tower.waitForExistence(timeout: Self.timeout), "XVI should find The Tower")
    XCTAssertFalse(majors.exists, "while searching, the results replace the groups")
    keepScreenshot(of: app, named: "Reference, search results")

    tower.tap()
    let title = app.staticTexts["reference.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "the result should open its card's detail")
    keepScreenshot(of: app, named: "Reference, card detail from search")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The system's text input: the keyboard on a watch that has one, or, on
  /// the 40 mm watch, which has no full keyboard, the system's text-input
  /// screen that opens in its place (#175).
  @MainActor
  private static func textInput(of app: XCUIApplication) -> XCUIElement {
    let keyboard = XCUIElement.ElementType.keyboard.rawValue
    let either = NSPredicate(format: "elementType == %lu OR identifier == 'TextInputHost'", keyboard)
    return app.descendants(matching: .any).matching(either).firstMatch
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
