import XCTest

/// Every screen the UI tests reach passes the system's accessibility audit
/// (A11Y-5): Draw, Settings, its decks and the page of one not owned, About, a
/// revealed card, its detail, the note editor, Reference, the Journal, and the
/// deck-failure screen.
///
/// The audit runs whole, with no issue handler, so every issue it finds fails
/// the test and none is filtered out. The activity it fails in names the
/// screen, and the log's next line the element.
///
/// Faults planted on watchOS 26.2 show what a pass is worth (#57). The audit
/// finds a button with neither label nor value, and one under about 20 points
/// across. It misses a control that has a value and no label, low contrast,
/// fixed-size text, clipped text, text hidden from VoiceOver and wrong traits,
/// so a person checks those before each release (docs/release-checklist.md).
/// It also misses what is off screen, and in a scrolling screen a control that
/// lies wholly in the safe area at its foot, so a test scrolls a screen's last
/// control whole onto the screen before it audits.
final class AccessibilityAuditUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testDrawItsCardAndSettingsPassTheAudit() throws {
    let app = launch(XCUIApplication.inMemoryJournal)
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitUntilHittable(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")
    try audit(app, "Draw at rest")

    app.buttons["draw.settings"].firstMatch.tap()
    try audit(app, "Settings", showing: app.switches["settings.reversals"].firstMatch)
    let lockedDeck = app.buttons["decks.premium-test"].firstMatch
    app.reach(lockedDeck, whole: true)
    try audit(app, "Settings, Decks")
    lockedDeck.tap()
    try audit(app, "A deck not owned", showing: app.staticTexts["deck.name"])
    app.reach(app.buttons["deck.restore"].firstMatch, whole: true)
    try audit(app, "A deck not owned, its foot")
    app.buttons["BackButton"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["deck.name"].waitForNonExistence(timeout: Self.timeout), "Back should close the page")
    app.reach(app.buttons["decks.restore"].firstMatch, whole: true)
    try audit(app, "Settings, Restore Purchases")
    let about = app.buttons["settings.about"].firstMatch
    app.reach(about, whole: true)
    try audit(app, "Settings, its foot")
    about.tap()
    try audit(app, "About", showing: app.staticTexts["about.title"])
    app.buttons["BackButton"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["about.title"].waitForNonExistence(timeout: Self.timeout), "Back should close About")
    app.buttons["Close"].firstMatch.tap()

    XCTAssertTrue(drawButton.waitUntilHittable(timeout: Self.timeout), "Close should return to Draw")
    drawButton.tap()
    // The info button appears once the card has turned over.
    let info = app.buttons["draw.info"]
    try audit(app, "A revealed card", showing: info)
    info.tap()
    try audit(app, "Card detail", showing: app.staticTexts["draw.detail.title"])
    let note = app.buttons["draw.detail.note"]
    app.reach(note, whole: true)
    try audit(app, "Card detail, its foot")
    note.tap()
    try audit(app, "Note editor", showing: app.descendants(matching: .any)["note.field"])
    app.reach(app.buttons["note.cancel"], whole: true)
    try audit(app, "Note editor, its foot")
  }

  @MainActor
  func testReferencePassesTheAudit() throws {
    let app = launch(XCUIApplication.openOn(.reference))
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitUntilHittable(timeout: Self.timeout), "the app should open on Reference")
    app.spendFirstTouch()
    try audit(app, "Reference, groups")
    majors.tap()
    let fool = app.buttons["reference.card.major.00"]
    try audit(app, "Reference, Major Arcana", showing: fool)
    fool.tap()
    try audit(app, "Reference, a card", showing: app.staticTexts["reference.detail.title"])
  }

  @MainActor
  func testTheJournalPassesTheAudit() throws {
    let app = launch(XCUIApplication.openOn(.journal) + XCUIApplication.reversedJournalEntry)
    let rows = app.collectionViews["journal.page"].cells
    let newest = rows.element(boundBy: 0)
    XCTAssertTrue(newest.waitForExistence(timeout: Self.timeout), "the Journal should list the pre-filled entries")
    XCTAssertTrue(newest.waitUntilHittable(timeout: Self.timeout), "the app should open on the Journal")
    app.spendFirstTouch()
    try audit(app, "Journal")
    app.reach(app.buttons["journal.select"].firstMatch, whole: true)
    try audit(app, "Journal, its foot")
    // The scroll may leave the newest row under the clock, so this opens the
    // one below it.
    rows.element(boundBy: 1).tap()
    try audit(app, "Journal, an entry", showing: app.staticTexts["journal.detail.title"])
    let delete = app.buttons["journal.detail.delete"]
    app.reach(delete, whole: true)
    try audit(app, "Journal, an entry's foot")
    delete.tap()
    // The dialog drops identifiers, so its Delete is found by its title.
    try audit(app, "Journal, the delete question", showing: app.buttons["Delete"])
  }

  @MainActor
  func testTheDeckFailureScreenPassesTheAudit() throws {
    let app = launch(["-ChronoTarotUITestFailFirstDeckLoad"])
    try audit(app, "Deck failed", showing: app.buttons["draw.retry"])
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// Launches the app with `arguments` and every setting pinned off (QE-8).
  @MainActor
  private func launch(_ arguments: [String]) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = arguments + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    return app
  }

  /// Audits what is on screen, once `element` is, under an activity that
  /// names the screen. Every issue found fails the test.
  @MainActor
  private func audit(_ app: XCUIApplication, _ screen: String, showing element: XCUIElement? = nil) throws {
    if let element {
      XCTAssertTrue(element.waitUntilHittable(timeout: Self.timeout), "\(screen) should be on screen")
    }
    try XCTContext.runActivity(named: "Accessibility audit: \(screen)") { activity in
      let attachment = XCTAttachment(screenshot: app.screenshot())
      attachment.name = screen
      attachment.lifetime = .keepAlways
      activity.add(attachment)
      try app.performAccessibilityAudit()
    }
  }
}
