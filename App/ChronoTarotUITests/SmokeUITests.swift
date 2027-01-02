import XCTest

/// The tracer's end-to-end path: launch on Draw, draw a card, skip its reveal,
/// open its detail, see its art at the full width of the screen, go back, leave
/// the card until it hints that it scrolls away, put it away, swipe to the
/// Journal, and find the same card there, once.
///
/// The detail is opened by a tap on the card, and the card put away by a swipe
/// that starts on it while the hint shows: what is written over the revealed
/// card never stands between the wearer and the card (#121, #280).
///
/// It launches with `-ChronoTarotUITestHoldReveal`, which Debug builds answer by
/// letting the orb's morph run and then holding the card's turn until it is
/// skipped. The outline the orb morphs into is `draw.outline`, and the card is
/// `draw.card` only once it shows, so the skipping tap lands while the card
/// itself is turning over, however slow the simulator is.
///
/// It needs no fixed seed: it reads whichever card was drawn from its detail
/// and looks for that name in the Journal. It keeps the journal in memory
/// for the launch, so the Journal lists this draw alone;
/// `AppGroupUITests` covers the journal on disk.
final class SmokeUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testADrawShowsUpInTheJournal() throws {
    let app = XCUIApplication()
    app.launchArguments = ["-ChronoTarotUITestHoldReveal"] + XCUIApplication.inMemoryJournal
      + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))

    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    checkTheOrbLiesAboveThePageIndicator(drawButton, in: app)

    // `exists` stays true while Draw is on a neighbouring page, so the spent
    // tap is checked with `isHittable`: Draw must be on screen and tappable
    // before it and still after it, or a regression could hide behind it (#89).
    let revealed = app.buttons["draw.card"]
    XCTAssertTrue(drawButton.isHittable, "Draw should be on screen and hittable before the first-touch tap")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")
    XCTAssertFalse(revealed.exists, "the first-touch tap should not draw")
    try audit(app, "Draw at rest")

    drawButton.tap()
    guard revealed.waitForExistence(timeout: Self.timeout) else {
      failWithoutReveal(app: app, drawButton: drawButton, revealed: revealed)
      return
    }

    // The morph has run and the turn is held, so the card is still turning
    // over: no info button.
    let info = app.buttons["draw.info"]
    XCTAssertFalse(info.exists, "the info button should wait until the card is revealed")
    keepScreenshot(of: app, named: "Draw, turning over")

    // A tap while the card turns over skips to the revealed card and opens nothing.
    revealed.tap()
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "a tap should skip to the revealed card")
    XCTAssertFalse(app.staticTexts["draw.detail.title"].exists, "the skipping tap must not also open card detail")
    keepScreenshot(of: app, named: "Draw, revealed")

    let cardLabel = revealed.label
    let cardName = nameFromDetail(app: app, card: revealed)
    XCTAssertTrue(info.waitForExistence(timeout: Self.timeout), "Done should return to the revealed card")

    // Left alone, the card hints that it scrolls away. A swipe up that starts
    // on it, at a finger's usual pace, does that. While the card's own button
    // heard the swipe, this one did nothing (#280).
    let hint = app.staticTexts["draw.scrollHint"]
    XCTAssertTrue(hint.waitForExistence(timeout: Self.stuck), "a card left alone should hint that it scrolls away")
    keepScreenshot(of: app, named: "Draw, the scroll hint")
    revealed.swipeUp()
    XCTAssertTrue(revealed.waitForNonExistence(timeout: Self.timeout), "a swipe on the card should put it away")
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the draw control should come back")

    app.swipeLeft()
    checkTheJournalLists(cardName, readAs: cardLabel, in: app)
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// How long to wait for the scroll hint, which a card offers after 8 seconds
  /// without a touch.
  private static let stuck: TimeInterval = 8 + timeout

  /// The height, in points, of a meaning's first line of text.
  private static let firstLine: CGFloat = 40

  /// The orb lies whole on the screen and above the page indicator, where a
  /// tap would turn the page instead of drawing, on every watch (S2, #175).
  @MainActor
  private func checkTheOrbLiesAboveThePageIndicator(_ drawButton: XCUIElement, in app: XCUIApplication) {
    let indicator = app.otherElements.matching(NSPredicate(format: "value BEGINSWITH 'page '")).firstMatch
    XCTAssertTrue(indicator.exists, "Draw's page should show the page indicator")
    XCTAssertTrue(
      drawButton.frame.minY >= app.frame.minY && drawButton.frame.maxY <= indicator.frame.minY,
      "the orb should be on screen, above the page indicator: \(drawButton.frame), \(indicator.frame)",
    )
  }

  /// The Journal lists the one draw, read as Draw read its card.
  ///
  /// One, because the taps and the swipe reached the card and nothing under it:
  /// Double Tap's draw-again sits beneath the card, and had it taken a tap the
  /// journal would hold a second draw. Counted in the journal, not by the card's
  /// name, which a second draw could turn up again (re: #146).
  @MainActor
  private func checkTheJournalLists(_ cardName: String, readAs cardLabel: String, in app: XCUIApplication) {
    let entries = app.staticTexts.matching(identifier: "journal.entry")
    let entry = entries.firstMatch
    XCTAssertTrue(entry.waitForExistence(timeout: Self.timeout), "the Journal should list the draw")
    XCTAssertEqual(entries.count, 1, "a tap or a swipe on the card or its hint must not draw again")
    // VoiceOver reads the entry as Draw read the card: its name, its
    // orientation and its deck (owner ruling 3 on #29, #171). Reversals are
    // pinned off here, so it lies upright.
    XCTAssertTrue(entry.label.hasPrefix("\(cardName), Upright, "), "the entry should read as upright: \(entry.label)")
    XCTAssertEqual(entry.label, cardLabel, "the entry should read as the drawn card did, deck and all")
    keepScreenshot(of: app, named: "Journal")
  }

  /// Fails the test because a tap on Draw revealed no card, and records what
  /// a second tap shows about the cause (#87).
  ///
  /// It keeps a screenshot and the whole accessibility hierarchy, then taps
  /// Draw once more. The test has already failed whatever happens next, so
  /// this second tap only narrows the cause:
  /// - If a card appears now, the first tap never reached the button's action.
  /// - If none does, either the draw is stuck (`requestDraw()` ran but the
  ///   draw itself never did, so the second tap changed nothing that
  ///   `.task(id:)` watches) or neither tap was delivered, for example because
  ///   Draw was not hittable. The hierarchy and screenshots tell those apart.
  @MainActor
  private func failWithoutReveal(app: XCUIApplication, drawButton: XCUIElement, revealed: XCUIElement) {
    keepScreenshot(of: app, named: "Draw, no card after the first tap")
    let hierarchy = app.debugDescription
    let attachment = XCTAttachment(string: hierarchy)
    attachment.name = "Accessibility hierarchy, no card after the first tap"
    attachment.lifetime = .keepAlways
    add(attachment)

    drawButton.tap()
    let cause = revealed.waitForExistence(timeout: Self.timeout)
      ? "A second tap revealed a card, so the first tap never reached the Draw button's action."
      : "No card after two taps: draw stuck, or taps not delivered. Check the hierarchy for a hittable Draw button."
    keepScreenshot(of: app, named: "Draw, after the second tap")
    XCTFail("a draw should reveal a card. \(cause)\nAccessibility hierarchy after the first tap:\n\(hierarchy)")
  }

  /// Opens the revealed card's detail with a tap on the card, reads the card's
  /// name from it, opens and closes its art at full width, and closes it with
  /// Done.
  @MainActor
  private func nameFromDetail(app: XCUIApplication, card: XCUIElement) -> String {
    let cardLabel = card.label
    card.tap()
    let title = app.staticTexts["draw.detail.title"]
    XCTAssertTrue(title.waitForExistence(timeout: Self.timeout), "a tap on the card should open card detail")
    let cardName = title.label
    XCTAssertFalse(cardName.isEmpty)
    XCTAssertTrue(cardLabel.hasPrefix(cardName), "the card's label should start with its name: \(cardLabel)")
    XCTAssertTrue(app.buttons["draw.detail.note"].isEnabled, "a saved card takes a note (FR-DRAW-6)")
    keepScreenshot(of: app, named: "Card detail")
    // Draw shares Reference's detail page, so its meaning is on screen as
    // detail opens too, on every watch (S1, owner ruling on #36).
    let meaning = app.descendants(matching: .any)["draw.detail.meaning"]
    XCTAssertTrue(meaning.waitForExistence(timeout: Self.timeout), "card detail should show the card's meaning")
    XCTAssertTrue(
      meaning.frame.minY >= app.frame.minY && meaning.frame.minY + Self.firstLine <= app.frame.maxY,
      "the meaning should be on screen as detail opens: meaning at \(meaning.frame), screen \(app.frame)",
    )

    checkTheArtOpensAtFullWidth(in: app, readAs: cardLabel)
    XCTAssertTrue(title.exists, "closing the art should return to card detail")

    app.buttons["draw.detail.done"].tap()
    XCTAssertTrue(title.waitForNonExistence(timeout: Self.timeout), "Done should close card detail")
    return cardName
  }

  /// A tap on the art in card detail opens it as wide as the screen and higher,
  /// so that it scrolls, and the sheet's own button closes it (#280).
  @MainActor
  private func checkTheArtOpensAtFullWidth(in app: XCUIApplication, readAs cardLabel: String) {
    let art = app.buttons["card.art"]
    XCTAssertTrue(art.waitForExistence(timeout: Self.timeout), "the art should be a button once it is decoded")
    art.tap()
    let card = app.images["card.fullWidth"]
    XCTAssertTrue(card.waitForExistence(timeout: Self.timeout), "a tap on the art should open it at full width")
    XCTAssertEqual(card.label, cardLabel, "it should be read as the drawn card was")
    XCTAssertEqual(card.frame.width, app.frame.width, accuracy: 1, "it should fill the width of the screen")
    XCTAssertGreaterThan(card.frame.height, app.frame.height, "a tall card should scroll")
    keepScreenshot(of: app, named: "Card at full width")
    app.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(card.waitForNonExistence(timeout: Self.timeout), "the close button should close the art")
  }

  /// Keeps a screenshot in the test results, pass or fail, so a CI run shows
  /// what each page looked like.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
