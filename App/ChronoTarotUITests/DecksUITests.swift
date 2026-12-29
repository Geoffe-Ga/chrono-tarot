import XCTest

/// Choosing a deck in Settings changes the deck Draw uses, at once and after
/// a relaunch (FR-DECK-1, FR-DECK-2, docs/adr/0030), and Reference opens in
/// its colours (DS-6), which the screenshots keep for a person to look at.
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

    launch(app, extra: XCUIApplication.openOn(.reference))
    openTheFool(app)
    app.terminate()
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The rows' identifiers, and the premium deck's name, from the manifests
  /// under DevelopmentDecks/.
  private static let freeDeck = "decks.development"
  private static let premiumDeck = "decks.premium-test"
  private static let premiumName = "Premium Test Deck"

  /// `DebugLaunchHooks.ownPremiumTestDeck` in ChronoTarotKit, which this
  /// target cannot import.
  private static let ownPremiumTestDeck = "-ChronoTarotUITestOwnPremiumTestDeck"

  @MainActor
  private func launch(_ app: XCUIApplication, extra: [String] = []) {
    app.launchArguments = [Self.ownPremiumTestDeck] + XCUIApplication.settingsOff(except: "activeDeck") + extra
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
  }

  /// Opens Reference's first card, keeping a screenshot of each page on the way.
  @MainActor
  private func openTheFool(_ app: XCUIApplication) {
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitForExistence(timeout: Self.timeout), "Reference should list the deck's groups")
    app.spendFirstTouch()
    XCTAssertTrue(majors.waitUntilHittable(timeout: Self.timeout), "the groups should be on screen")
    keepScreenshot(of: app, named: "Reference, groups in the premium test deck's colours")
    majors.tap()
    let fool = app.buttons["reference.card.major.00"]
    XCTAssertTrue(fool.waitForExistence(timeout: Self.timeout), "the Major Arcana should list the Fool")
    fool.tap()
    XCTAssertTrue(
      app.staticTexts["reference.detail.title"].waitForExistence(timeout: Self.timeout),
      "the Fool should open its detail",
    )
    keepScreenshot(of: app, named: "Reference, a card in the premium test deck's colours")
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
    app.scrollUntilExists(row)
    if !row.isSelected {
      app.tapBelowBar(row)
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

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
