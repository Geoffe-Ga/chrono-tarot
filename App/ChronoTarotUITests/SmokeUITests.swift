import XCTest

final class SmokeUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testAppOpensOnDraw() {
    let app = XCUIApplication()
    app.launch()

    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.launchTimeout))
    XCTAssertTrue(app.staticTexts["Draw"].waitForExistence(timeout: Self.launchTimeout))
  }

  // MARK: Private

  private static let launchTimeout: TimeInterval = 10
}
