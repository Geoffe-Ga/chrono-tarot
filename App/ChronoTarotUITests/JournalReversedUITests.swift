import XCTest

/// How the Journal shows a reversed entry (owner ruling 3 on #29, A11Y-1,
/// A11Y-4): VoiceOver reads the card's name, "Reversed" and the deck once,
/// and the "Reversed" caption is drawn under the name.
///
/// It launches with `-ChronoTarotUITestReversedJournalEntry`, which Debug
/// builds answer with a journal in memory that already holds The Fool from
/// the Development Deck, drawn upright and then reversed. The entries are
/// fixed test data, not a seeded draw, which the app never allows (QE-8).
///
/// On watchOS, VoiceOver reads a list row as one element, the row's cell,
/// whose label joins its children's labels. The caption is hidden from
/// VoiceOver because the name's label already says reversed: without that,
/// the cell reads "…, Reversed" a second time. XCUITest still lists the
/// hidden caption, with its frame, so the test finds it there to prove it is
/// drawn, and checks the cell's label to prove VoiceOver hears it once.
final class JournalReversedUITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testAReversedEntryReadsOnceAsReversedAndShowsItsCaption() {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.reversedJournalEntry + XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    // The swipe must not be the simulator's first synthesized touch (#87).
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen")
    app.swipeLeft()

    let names = app.staticTexts.matching(identifier: "journal.entry")
    let newest = names.element(boundBy: 0)
    XCTAssertTrue(newest.waitForExistence(timeout: Self.timeout), "the Journal should list the pre-filled entries")
    XCTAssertEqual(names.count, 2, "the Journal should list the two pre-filled entries and nothing else")

    // Newest first: the reversed draw came a minute after the upright one.
    let reversedLabel = "\(Self.card), Reversed, \(Self.deck)"
    let uprightLabel = "\(Self.card), Upright, \(Self.deck)"
    XCTAssertEqual(newest.label, reversedLabel, "the name should read name, reversed, deck")
    XCTAssertEqual(names.element(boundBy: 1).label, uprightLabel, "the name should read name, upright, deck")

    // What VoiceOver reads for each row: the orientation once, never the
    // caption's "Reversed" again after the deck.
    let page = app.collectionViews["journal.page"]
    let rows = page.cells
    XCTAssertEqual(rows.count, 2, "each entry should be one row of the list")
    let reversedRow = rows.element(boundBy: 0)
    let uprightRow = rows.element(boundBy: 1)
    XCTAssertEqual(reversedRow.label, reversedLabel, "VoiceOver should read the reversed row's orientation once")
    XCTAssertEqual(uprightRow.label, uprightLabel, "VoiceOver should read the upright row as name, upright, deck")

    // The caption is drawn, a word and not colour alone (A11Y-4), in the
    // reversed row and in no other.
    let captions = page.staticTexts.matching(identifier: "journal.reversed")
    XCTAssertEqual(captions.count, 1, "only the reversed entry should carry the caption")
    let caption = captions.element(boundBy: 0)
    XCTAssertEqual(caption.label, "Reversed", "the caption should say Reversed")
    XCTAssertFalse(caption.frame.isEmpty, "the caption should be laid out: \(caption.frame)")
    XCTAssertTrue(reversedRow.frame.contains(caption.frame), "the caption should sit in the reversed row")
    XCTAssertFalse(uprightRow.frame.intersects(caption.frame), "the caption should not reach the upright row")
    // Under the name: the name's element takes the whole row's frame, since
    // its label speaks for the row, so the name's own line cannot be read.
    // What can be: the row keeps at least a line above the caption, where
    // the name is drawn.
    XCTAssertGreaterThanOrEqual(
      caption.frame.minY - reversedRow.frame.minY,
      caption.frame.height,
      "the caption should sit under the name, a line down the row: \(caption.frame) in \(reversedRow.frame)",
    )
    keepScreenshot(of: app, named: "Journal, reversed and upright")
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The pre-filled entries' card and deck, as
  /// `DebugLaunchHooks.reversedJournalFixtures` names them.
  private static let card = "The Fool"
  private static let deck = "Development Deck"

  /// Keeps a screenshot in the test results, pass or fail.
  @MainActor
  private func keepScreenshot(of app: XCUIApplication, named name: String) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
