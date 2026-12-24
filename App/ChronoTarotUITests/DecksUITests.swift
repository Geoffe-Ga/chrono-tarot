import XCTest

/// Choosing a deck in Settings changes the deck Draw uses, at once and after
/// a relaunch (FR-DECK-1, FR-DECK-2, docs/adr/0030).
///
/// The launches use the Debug-only argument that makes the wearer own the
/// generated premium deck, because nothing can be bought yet (IAP-11). The
/// active deck is not pinned, so the choice is stored as the app stores it,
/// and the test starts from the free deck whatever an earlier run left.
final class DecksUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testAChosenDeckIsUsedAtOnceAndAfterARelaunch() {
    let app = XCUIApplication()
    launch(app)
    openDecks(app)
    choose(Self.freeDeck, in: app)
    choose(Self.premiumDeck, in: app)
    XCTAssertFalse(app.buttons[Self.freeDeck].firstMatch.isSelected, "only one deck is active")
    keepScreenshot(of: app, named: "Settings, the premium test deck active")

    app.buttons["Close"].firstMatch.tap()
    expectDraw(app, shows: Self.premiumName)
    app.terminate()

    launch(app)
    expectDraw(app, shows: Self.premiumName)
    keepScreenshot(of: app, named: "Draw, the chosen deck after a relaunch")
    app.terminate()
  }

  /// Without the argument the wearer has bought nothing, as in every Release
  /// build: the premium deck is listed, says so, and is no button (IAP-8).
  @MainActor
  func testADeckNotOwnedIsListedAndCannotBeChosen() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    openDecks(app)
    let locked = app.staticTexts[Self.premiumDeck].firstMatch
    reach(locked, in: app)
    XCTAssertTrue(locked.label.contains(Self.premiumName), "the row should name the deck: \(locked.label)")
    XCTAssertTrue(locked.label.contains("Not owned"), "the row should say it is not owned: \(locked.label)")
    XCTAssertFalse(app.buttons[Self.premiumDeck].exists, "a deck that is not owned should be no button")
    XCTAssertTrue(app.buttons[Self.freeDeck].firstMatch.isSelected, "the free deck should be active")
    keepScreenshot(of: app, named: "Settings, a deck not owned")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// How long a row may take to appear before the test scrolls for it.
  private static let settle: TimeInterval = 2

  /// More swipes than the whole of Settings is screens long.
  private static let swipesToReach = 6

  /// The rows' identifiers, and the premium deck's name, from the manifests
  /// under DevelopmentDecks/.
  private static let freeDeck = "decks.development"
  private static let premiumDeck = "decks.premium-test"
  private static let premiumName = "Premium Test Deck"

  /// `DebugLaunchHooks.ownPremiumTestDeck` in ChronoTarotKit, which this
  /// target cannot import.
  private static let ownPremiumTestDeck = "-ChronoTarotUITestOwnPremiumTestDeck"

  @MainActor
  private func launch(_ app: XCUIApplication) {
    app.launchArguments = [Self.ownPremiumTestDeck] + XCUIApplication.settingsOff(except: "activeDeck")
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
  }

  @MainActor
  private func openDecks(_ app: XCUIApplication) {
    XCTAssertTrue(app.buttons["draw.button"].waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    XCTAssertTrue(
      app.switches["settings.reversals"].firstMatch.waitForExistence(timeout: Self.timeout),
      "the gear should open Settings",
    )
  }

  /// Taps the deck's row, unless it is active already, and waits until it is.
  @MainActor
  private func choose(_ deck: String, in app: XCUIApplication) {
    let row = app.buttons[deck].firstMatch
    reach(row, in: app)
    if !row.isSelected {
      row.tap()
    }
    let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: row)
    XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: Self.timeout), .completed, "\(deck) should be active")
  }

  @MainActor
  private func expectDraw(_ app: XCUIApplication, shows name: String) {
    let deck = app.staticTexts["draw.deckName"]
    XCTAssertTrue(deck.waitForExistence(timeout: Self.timeout), "Draw should name its deck")
    let named = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", name), object: deck)
    XCTAssertEqual(XCTWaiter.wait(for: [named], timeout: Self.timeout), .completed, "Draw should show \(name)")
  }

  /// Scrolls until the row `element` is on screen and hittable, and no
  /// further: a watch list builds its rows as they come near, so it may not
  /// exist before. Each swipe is a gesture the simulator may drop (#217), so
  /// one is made only while the row is not there, and a dropped one is made
  /// again.
  @MainActor
  private func reach(_ element: XCUIElement, in app: XCUIApplication) {
    var swipes = 0
    var isReached = element.waitUntilHittable(timeout: Self.settle)
    while !isReached, swipes < Self.swipesToReach {
      app.swipeUp(velocity: .slow)
      swipes += 1
      isReached = element.waitUntilHittable(timeout: Self.settle)
    }
    XCTAssertTrue(isReached, "\(element) should come on screen")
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
