import XCTest

/// DIAGNOSTIC for #30 on watchOS 27, removed before merge. Each test varies
/// one thing around a single Double Tap at the draw control and records
/// whether it drew.
final class DoubleTapDiagnosticUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testD1NoFirstTouch() {
    let app = launch()
    perform(app, named: "D1 no first touch")
  }

  @MainActor
  func testD2FirstTouchThenSettle() {
    let app = launch()
    app.spendFirstTouch()
    settle(3)
    perform(app, named: "D2 first touch, 3 s settle")
  }

  @MainActor
  func testD3TwoDoubleTaps() {
    let app = launch()
    app.spendFirstTouch()
    XCUIDevice.shared.perform(handGesture: .doubleTap)
    settle(2)
    perform(app, named: "D3 second Double Tap")
  }

  @MainActor
  func testD4NoPager() {
    let app = launch(extra: ["-ChronoTarotDiagNoPager"])
    app.spendFirstTouch()
    settle(2)
    perform(app, named: "D4 no pager")
  }

  @MainActor
  func testD5NoPagerNoFirstTouch() {
    let app = launch(extra: ["-ChronoTarotDiagNoPager"])
    settle(2)
    perform(app, named: "D5 no pager, no first touch")
  }

  // MARK: Private

  @MainActor
  private func launch(extra: [String] = []) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestHoldReveal"] + XCUIApplication.settingsOff + extra
    app.launch()
    XCTAssertTrue(app.buttons["draw.button"].waitForExistence(timeout: 10))
    return app
  }

  @MainActor
  private func settle(_ seconds: TimeInterval) {
    _ = XCUIApplication().buttons["diag.never"].waitForExistence(timeout: seconds)
  }

  @MainActor
  private func perform(_ app: XCUIApplication, named name: String) {
    XCUIDevice.shared.perform(handGesture: .doubleTap)
    let drew = app.buttons["draw.card"].waitForExistence(timeout: 5) || app.buttons["draw.outline"].exists
    let shot = XCTAttachment(screenshot: app.screenshot())
    shot.name = name
    shot.lifetime = .keepAlways
    add(shot)
    let tree = XCTAttachment(string: app.debugDescription)
    tree.name = "\(name) hierarchy"
    tree.lifetime = .keepAlways
    add(tree)
    XCTAssertTrue(
      drew,
      "DIAG \(name): Double Tap did not draw; supportsHandGestures=\(XCUIDevice.shared.supportsHandGestures)",
    )
  }
}
