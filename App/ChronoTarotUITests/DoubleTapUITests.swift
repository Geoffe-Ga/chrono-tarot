import XCTest

/// Double Tap draws a card on the Draw area, and nowhere else (S2, UX-3), and
/// presses Retry on the deck-failure screen.
///
/// The draws launch with `-ChronoTarotUITestHoldReveal`, which Debug builds
/// answer by holding each card's turn until it is skipped, so the test sees a
/// draw begin and can tell one draw from the next without racing the reveal.
/// Each test asserts the simulator performs hand gestures rather than skip
/// when it does not.
///
/// These tests run on watchOS 26 only, by design. The watchOS 27.2 simulator
/// accepts the Double Tap and reports `supportsHandGestures`, but delivers the
/// gesture to no `handGestureShortcut` in the app: with or without the first
/// touch, after a wait, twice running, and with Draw outside its paged
/// TabView (#30, CI runs 48917277196 and 48919891663). So
/// scripts/watch-sim.sh leaves this class out of its watchOS 27 runs, and fails
/// any watchOS 26 run in which it ran no test. Double Tap on watchOS 27 is
/// checked on a device until a runtime delivers the gesture (re: #139).
final class DoubleTapUITests: XCTestCase {
  // MARK: Internal

  /// S2's Double Tap half: from launch, one Double Tap draws a card, and on a
  /// revealed card a Double Tap draws again (assumed default on #30).
  @MainActor
  func testOneDoubleTapFromLaunchDrawsACardAndAnotherDrawsAgain() {
    let app = launchOnDraw()

    XCUIDevice.shared.perform(handGesture: .doubleTap)
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "one Double Tap from launch should draw a card")
    keepScreenshot(of: app, named: "Draw, after one Double Tap")

    // Skip the held turn to the revealed card.
    card.tap()
    let info = app.buttons["draw.info"]
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "a tap should skip to the revealed card")

    // On the revealed card, Double Tap draws again. The info button going,
    // and staying gone while the new card's turn is held, is the proof: the
    // card was on screen before the gesture, so its presence alone proves
    // nothing. But it must still be there, turning over: a regression that
    // returned to the orb would also take the info button away. No outline
    // appears, since no orb is on screen to morph from (re: #137, #152).
    XCUIDevice.shared.perform(handGesture: .doubleTap)
    XCTAssertTrue(info.waitForNonExistence(timeout: Self.timeout), "Double Tap on a revealed card should draw again")
    XCTAssertTrue(card.exists, "the new card should turn over in the last one's place, not return to the orb")
    XCTAssertFalse(app.buttons["draw.outline"].exists, "a draw from a revealed card turns over in its place")
    keepScreenshot(of: app, named: "Draw, after a second Double Tap")
  }

  /// Double Tap draws on the Draw area only: on the Journal page it draws
  /// nothing (UX-3).
  @MainActor
  func testDoubleTapOnTheJournalDrawsNothing() {
    doubleTapDrawsNothing(on: "journal.page", reachedBy: .left)
  }

  /// Nor on the Reference page, on Draw's other side (UX-3, re: #137).
  @MainActor
  func testDoubleTapOnReferenceDrawsNothing() {
    doubleTapDrawsNothing(on: "reference.page", reachedBy: .right)
  }

  /// On the deck-failure screen, Double Tap presses Retry, the screen's
  /// primary action (assumed default on #30).
  @MainActor
  func testDoubleTapRetriesADeckThatFailedToLoad() {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestFailFirstDeckLoad"] + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let heading = app.staticTexts["draw.deckFailed"]
    XCTAssertTrue(heading.waitForExistence(timeout: Self.timeout), "a deck that failed should show the failure screen")
    app.spendFirstTouch()
    XCTAssertTrue(heading.exists, "the first-touch tap should leave the failure screen in place")
    XCTAssertTrue(XCUIDevice.shared.supportsHandGestures, "the simulator should perform hand gestures")

    XCUIDevice.shared.perform(handGesture: .doubleTap)
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "Double Tap should Retry and bring back Draw")
    XCTAssertFalse(heading.exists, "a deck that loaded should clear the failure screen")
  }

  // MARK: Private

  /// Which way a swipe from Draw moves the pages.
  private enum Swipe {
    case left
    case right
  }

  private static let timeout: TimeInterval = 10

  /// Launches on Draw, swipes `swipe` to the page that shows the element
  /// `identifier`, confirms that page is on screen, Double Taps there, and
  /// swipes back to find nothing drawn.
  @MainActor
  private func doubleTapDrawsNothing(on identifier: String, reachedBy swipe: Swipe) {
    let app = launchOnDraw()

    let drawButton = app.buttons["draw.button"]
    switch swipe {
    case .left: app.swipeLeft()
    case .right: app.swipeRight()
    }
    // `exists` stays true while a page is a neighbour of the one on screen,
    // so each change of page is checked by where the page is (#89).
    XCTAssertTrue(drawButton.waitUntilNotHittable(timeout: Self.timeout), "the swipe should leave Draw")
    // The page identifier sits on a container, so it is matched in any
    // element type, and `firstMatch` keeps the query unambiguous should the
    // platform also hand the identifier to a child. A page is asked where it
    // is, never whether it is hittable (#279). That nothing covers it shows
    // below, where a swipe on it brings Draw back.
    let page = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    XCTAssertTrue(page.waitUntilOnScreen(timeout: Self.timeout), "the swipe should reach \(identifier)")

    XCUIDevice.shared.perform(handGesture: .doubleTap)
    keepScreenshot(of: app, named: "\(identifier), after Double Tap")

    switch swipe {
    case .left: app.swipeRight()
    case .right: app.swipeLeft()
    }
    XCTAssertTrue(drawButton.waitUntilHittable(timeout: Self.timeout), "the swipe back should return to Draw")
    XCTAssertFalse(app.buttons["draw.card"].exists, "Double Tap away from Draw must not draw")
    XCTAssertFalse(app.buttons["draw.outline"].exists, "Double Tap away from Draw must not draw")
  }

  /// Launches on Draw with every setting off and the reveal held, spends
  /// the first touch, and checks the simulator can perform hand gestures.
  @MainActor
  private func launchOnDraw() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestHoldReveal"] + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    XCTAssertTrue(drawButton.isHittable, "Draw should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")
    XCTAssertFalse(app.buttons["draw.card"].exists, "the first-touch tap should not draw")
    XCTAssertTrue(XCUIDevice.shared.supportsHandGestures, "the simulator should perform hand gestures")
    return app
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
