import XCTest

/// A deck the wearer does not own shows its preview cards and no other, in
/// Decks and in Reference, and Restore Purchases is in Settings and on its page
/// (FR-DECK-3, FR-REF-8, FR-SET-1, IAP-5, IAP-8, docs/adr/0035).
///
/// No launch argument makes the wearer own anything, as in every Release
/// build. A Debug build's store has a price for the generated premium deck
/// and charges nothing. It holds no purchase of the wearer's, so a restore finds
/// none and asks for no password.
final class DeckPageUITests: XCTestCase {
  // MARK: Internal

  /// Restore Purchases ends Settings and the deck's page, and says on each how
  /// it ended (IAP-5, FR-SET-1). The row opens the deck's page, not the deck,
  /// and buying it there turns the open page from Buy to Use This Deck.
  ///
  /// The restores come before the purchase, so there is nothing for them to
  /// find.
  @MainActor
  func testADeckNotOwnedOpensItsPageWhereItIsRestoredAndBought() throws {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.buttons["draw.button"].waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    app.buttons["draw.settings"].firstMatch.tap()
    try audit(app, "Settings", showing: app.switches["settings.reversals"].firstMatch)
    let row = app.buttons["decks.premium-test"].firstMatch
    app.reach(row, whole: true)
    try audit(app, "Settings, Decks")
    try restore(with: "decks.restore", in: app, screen: "Settings")

    XCTAssertTrue(row.label.contains(Self.premiumName), "the row should name the deck: \(row.label)")
    XCTAssertTrue(row.label.contains("Not owned"), "the row should say it is not owned: \(row.label)")
    XCTAssertFalse(row.isSelected, "a deck that is not owned should not be active")
    // The line may have moved the row up, as far as behind the bar.
    app.bringBelowBar(row)
    app.tapBelowBar(row)
    try audit(app, "A deck not owned", showing: app.staticTexts["deck.name"])
    XCTAssertEqual(app.staticTexts["deck.name"].label, Self.premiumName)
    XCTAssertTrue(app.images["deck.preview.major.04"].exists, "the page should show the deck's preview cards")
    XCTAssertFalse(app.images["deck.preview.major.00"].exists, "and no other card")
    try restore(with: "deck.restore", in: app, screen: "A deck not owned")

    buy(in: app)
    app.buttons["BackButton"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["deck.name"].waitForNonExistence(timeout: Self.timeout), "Back should close the page")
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
    app.scrollUntilExists(deck)
    XCTAssertTrue(deck.label.contains("4 preview cards"), "the row should count the preview cards: \(deck.label)")
    app.tapBelowBar(deck)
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

  /// Audits the Restore Purchases button `identifier` whole on the screen, taps
  /// it and reads the line it brings. The line must be in sight with no
  /// scrolling: a haptic alone would be the only sign of a failure otherwise
  /// (UX-5). So the button is dragged only just onto the screen, not scrolled
  /// to by its tap, and the line comes in where the app has to show it.
  @MainActor
  private func restore(with identifier: String, in app: XCUIApplication, screen: String) throws {
    let button = app.buttons[identifier].firstMatch
    app.reach(button, whole: true)
    try audit(app, "\(screen), Restore Purchases")
    let line = app.staticTexts["decks.restore.nothing"].firstMatch
    XCTAssertFalse(line.exists, "\(screen) should say nothing before it is asked")
    app.tapBelowBar(button)
    XCTAssertTrue(line.waitForExistence(timeout: Self.timeout), "\(screen) should say how the restore ended")
    XCTAssertEqual(line.label, "No purchases were found for this Apple Account")
    let isWhole = line.waitUntilWhole(timeout: Self.timeout)
    XCTAssertTrue(isWhole, "\(screen) should show the whole line: \(line.frame) in \(app.frame)")
    keepScreenshot(of: app, named: "\(screen), nothing found to restore")
  }

  /// Buys the deck whose page is open, which then offers to use it.
  @MainActor
  private func buy(in app: XCUIApplication) {
    let buy = app.buttons["deck.buy"].firstMatch
    let restore = app.buttons["deck.restore"].firstMatch
    XCTAssertEqual(restore.frame.midX, buy.frame.midX, accuracy: 1, "Restore Purchases should line up with Buy")
    XCTAssertTrue(buy.label.contains("$0.00"), "Buy should name the store's price: \(buy.label)")
    app.scrollAndTap(buy)
    let use = app.buttons["deck.use"].firstMatch
    XCTAssertTrue(use.waitForExistence(timeout: Self.timeout), "once bought, the open page should offer to use it")
    XCTAssertFalse(buy.exists, "and no longer to buy it")
    keepScreenshot(of: app, named: "A deck's page, just bought")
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
