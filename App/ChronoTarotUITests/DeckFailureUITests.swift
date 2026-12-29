import XCTest

/// A deck that fails to load shows the failure screen, and Retry recovers it
/// without a relaunch (FR-DRAW-8).
///
/// The bundled deck never fails on its own, so the test launches with the
/// Debug-only argument that makes the app's deck source fail its first read
/// and serve the bundled decks after that (QE-8). Release builds compile the
/// argument out, and the archive guard fails an archive that contains it.
///
/// The card drawn after Retry shows the recovered deck works: it turns over by
/// itself, and the info button opens its detail, which takes a note (FR-DRAW-5,
/// FR-DRAW-6). The journal is in memory, so the draw is saved and leaves nothing
/// behind. Each screen on the way is audited (`audit(_:_:showing:)`).
final class DeckFailureUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testRetryRecoversADeckThatFailedToLoad() throws {
    let app = XCUIApplication()
    app.launchArguments = [Self.failFirstDeckLoad] + XCUIApplication.inMemoryJournal + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let heading = app.staticTexts["draw.deckFailed"]
    XCTAssertTrue(heading.waitForExistence(timeout: Self.timeout), "a deck that failed should show the failure screen")
    XCTAssertTrue(app.staticTexts["draw.deckFailedMessage"].exists, "the failure screen should explain itself")
    XCTAssertFalse(app.buttons["draw.button"].exists, "Draw should not be offered while the deck has failed")

    let retry = app.buttons["draw.retry"]
    XCTAssertTrue(retry.isHittable, "Retry should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(heading.exists, "the first-touch tap should leave the failure screen in place")
    try audit(app, "Deck failed", showing: retry)

    retry.tap()
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "Retry should load the deck and bring back Draw")
    XCTAssertFalse(heading.exists, "a deck that loaded should clear the failure screen")

    drawButton.tap()
    let card = app.buttons["draw.card"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "the recovered deck should draw a card")
    // The reveal ends by itself; the info button appears once it has.
    let info = app.buttons["draw.info"]
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "the drawn card should finish turning over")
    try audit(app, "A revealed card", showing: info)

    info.tap()
    try auditDetailAndNoteEditor(in: app)
  }

  // MARK: Private

  /// The Debug-only launch argument, as `CompositionRoot.live()` reads it.
  private static let failFirstDeckLoad = "-ChronoTarotUITestFailFirstDeckLoad"

  private static let timeout: TimeInterval = 10

  /// Audits the drawn card's detail, from its name to its note action, and the
  /// note editor that opens from it.
  @MainActor
  private func auditDetailAndNoteEditor(in app: XCUIApplication) throws {
    let title = app.staticTexts["draw.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "the drawn card should open its detail")
    XCTAssertFalse(title.label.isEmpty, "the card drawn from the recovered deck should have a name")
    try audit(app, "Card detail", showing: title)
    let note = app.buttons["draw.detail.note"]
    app.reach(note, whole: true)
    try audit(app, "Card detail, its foot")
    app.tapBelowBar(note)
    try audit(app, "Note editor", showing: app.descendants(matching: .any)["note.field"])
  }
}
