import XCTest

/// A deck the wearer does not own shows its preview cards and no other, in
/// Decks and in Reference (FR-DECK-3, FR-REF-8, IAP-8, docs/adr/0035).
///
/// No launch argument makes the wearer own anything, as in every Release
/// build. A Debug build's store has a price for the generated premium deck
/// and charges nothing.
final class LockedDeckUITests: XCTestCase {
  // MARK: Internal

  /// The row opens the deck's page, not the deck, and buying it there turns
  /// the open page from Buy to Use This Deck.
  @MainActor
  func testADeckNotOwnedOpensItsPageWhereItIsBought() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.buttons["draw.button"].waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    let row = app.buttons["decks.premium-test"].firstMatch
    app.reach(row)
    XCTAssertTrue(row.label.contains(Self.premiumName), "the row should name the deck: \(row.label)")
    XCTAssertTrue(row.label.contains("Not owned"), "the row should say it is not owned: \(row.label)")
    XCTAssertFalse(row.isSelected, "a deck that is not owned should not be active")
    keepScreenshot(of: app, named: "Settings, a deck not owned")

    row.tap()
    XCTAssertTrue(app.staticTexts["deck.name"].waitForExistence(timeout: Self.timeout), "the row should open its page")
    XCTAssertEqual(app.staticTexts["deck.name"].label, Self.premiumName)
    XCTAssertTrue(app.images["deck.preview.major.04"].exists, "the page should show the deck's preview cards")
    XCTAssertFalse(app.images["deck.preview.major.00"].exists, "and no other card")
    keepScreenshot(of: app, named: "A locked deck's page, its preview cards")

    let buy = app.buttons["deck.buy"].firstMatch
    app.reach(buy)
    XCTAssertTrue(buy.label.contains("$0.00"), "Buy should name the store's price: \(buy.label)")
    keepScreenshot(of: app, named: "A locked deck's page, its price")
    buy.tap()
    let use = app.buttons["deck.use"].firstMatch
    XCTAssertTrue(use.waitForExistence(timeout: Self.timeout), "once bought, the open page should offer to use it")
    XCTAssertFalse(buy.exists, "and no longer to buy it")
    app.reach(use)
    keepScreenshot(of: app, named: "A deck's page, just bought")
  }

  @MainActor
  func testReferenceListsALockedDecksPreviewCardsAlone() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff + XCUIApplication.openOn(.reference)
    app.launch()
    XCTAssertTrue(
      app.buttons["reference.group.major"].waitUntilHittable(timeout: Self.timeout),
      "the app should open on Reference",
    )
    app.spendFirstTouch()
    let deck = app.buttons["reference.locked.premium-test"].firstMatch
    app.reach(deck)
    XCTAssertTrue(deck.label.contains("4 preview cards"), "the row should count the preview cards: \(deck.label)")
    keepScreenshot(of: app, named: "Reference, a deck not owned")

    deck.tap()
    let emperor = app.buttons["reference.card.major.04"].firstMatch
    XCTAssertTrue(emperor.waitForExistence(timeout: Self.timeout), "the deck should list its preview cards")
    XCTAssertFalse(app.buttons["reference.card.major.00"].exists, "and no other card")
    keepScreenshot(of: app, named: "Reference, a locked deck's preview cards")

    emperor.tap()
    XCTAssertTrue(
      app.staticTexts["reference.detail.title"].waitForExistence(timeout: Self.timeout),
      "a preview card should open its detail",
    )
    keepScreenshot(of: app, named: "Reference, a preview card's detail")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The premium deck's name, from its manifest under DevelopmentDecks/.
  private static let premiumName = "Premium Test Deck"

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
