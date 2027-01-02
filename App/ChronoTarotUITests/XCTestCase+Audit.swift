import XCTest

/// The system's accessibility audit, run on every screen the UI tests reach
/// (A11Y-5).
///
/// A test audits the screens it goes through anyway, so no gesture is made only
/// to reach one (#97):
/// - `SmokeUITests`: Draw at rest
/// - `DeckFailureUITests`: the deck-failure screen, a revealed card, its detail
///   to its foot, and the note editor
/// - `DeckPageUITests`: Settings to Restore Purchases, and the page of a deck
///   not owned to its foot
/// - `AboutUITests`: Settings' foot, and About
/// - `ReferenceUITests`: Reference's groups, a group's cards, and a card
/// - `JournalDeleteUITests`: the Journal, an entry to its foot, the note
///   editor's foot, and the delete question
/// - `JournalSelectUITests`: the Journal while choosing, and its foot
///
/// The audit runs whole, with no issue handler, so every issue it finds fails
/// the test and none is filtered out. The activity it fails in names the
/// screen, and the log's next line the element. The test then goes on, so one
/// screen's issue does not hide the next screen's.
///
/// Faults planted on watchOS 26.2 show what a pass is worth (#57). The audit
/// finds a button with neither label nor value, and one under about 20 points
/// across. It misses a control that has a value and no label, low contrast,
/// fixed-size text, clipped text, text hidden from VoiceOver and wrong traits,
/// so a person checks those before each release (docs/release-checklist.md).
/// It also misses what is off screen, and in a scrolling screen a control that
/// lies wholly in the safe area at its foot, so a test has a screen's last
/// control whole on the screen before it audits.
@MainActor
extension XCTestCase {
  /// Audits what is on screen, once `element` is, under an activity that
  /// names the screen. Every issue found fails the test.
  func audit(_ app: XCUIApplication, _ screen: String, showing element: XCUIElement? = nil) throws {
    if let element {
      XCTAssertTrue(element.waitUntilHittable(timeout: 10), "\(screen) should be on screen")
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
