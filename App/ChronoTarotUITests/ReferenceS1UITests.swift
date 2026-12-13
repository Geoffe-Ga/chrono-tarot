import XCTest

/// S1: any card's meaning is on screen within three interactions of opening
/// Reference (docs/SPEC.md 3.3).
///
/// The worst case is the last card of the largest group in the deck's
/// running order: the Major Arcana's last card, `major.21` in the
/// development pack the Debug build bundles (docs/adr/0016). It is reached
/// by a tap on the group, one turn of the Digital Crown, and a tap on the
/// card, each made and counted through ``InteractionCounter``. Swiping from
/// Draw to Reference opens Reference, and is not counted.
///
/// Every element is found by an identifier keyed on a position or a group,
/// never by a card's words, so the test holds whichever deck is bundled.
///
/// S1 holds on every watch watchOS 26 runs on (owner ruling on #36,
/// 2026-12-12): CI runs this test on the 46 mm simulator and again on the 40
/// mm one, the smallest screen (`WATCH_SIM_SCREEN=40mm`).
final class ReferenceS1UITests: XCTestCase {
  // MARK: Internal

  @MainActor
  func testTheWorstCaseCardsMeaningIsOnScreenWithinThreeInteractions() {
    let app = openReference()
    // A fresh launch pins the cards last viewed empty, so Reference shows no
    // recents section (re: #158). The end of the test shows the section
    // appearing once a card is viewed, so its absence here is not vacuous.
    XCTAssertFalse(
      app.staticTexts["reference.recents"].exists,
      "a fresh launch should show no recently viewed cards",
    )
    keepScreenshot(of: app, named: "S1, Reference opened")

    var counter = InteractionCounter()
    counter.tap(app.buttons["reference.group.major"])
    XCTAssertTrue(
      app.buttons["reference.card.major.00"].waitForExistence(timeout: Self.timeout),
      "the Major Arcana should list their first card",
    )
    let worstCard = app.buttons["reference.card.\(Self.worstCase)"]
    XCTAssertFalse(worstCard.exists && worstCard.isHittable, "\(Self.worstCase) should start out of reach")
    counter.turnCrown(by: Self.crownToTheEnd)
    XCTAssertTrue(
      waitUntilHittable(worstCard),
      "one turn of the Crown should bring \(Self.worstCase) within reach",
    )
    keepScreenshot(of: app, named: "S1, after the Crown")
    counter.tap(worstCard)

    let meaning = app.descendants(matching: .any)["reference.detail.meaning.upright"]
    XCTAssertTrue(meaning.waitForExistence(timeout: Self.timeout), "\(Self.worstCase) should open its detail")
    keepScreenshot(of: app, named: "S1, \(Self.worstCase) detail")
    let frames = "meaning at \(meaning.frame), screen \(app.frame), bar \(app.navigationBars.firstMatch.frame)"
    keep(frames, named: "S1, frames")
    XCTAssertTrue(
      isOnScreen(meaning, in: app),
      "\(Self.worstCase)'s meaning should be on screen as its detail opens, not below it: \(frames)",
    )
    XCTAssertEqual(counter.log, [.tap, .crown, .tap], "every interaction should be counted")
    XCTAssertLessThanOrEqual(
      counter.count,
      Self.interactionBudget,
      "\(Self.worstCase)'s meaning took \(counter.count) interactions; S1 allows \(Self.interactionBudget)",
    )

    showsTheCardViewed(in: app)
  }

  // MARK: Private

  private static let timeout: TimeInterval = 10

  /// The worst-case card: the last of the largest group, in running order.
  private static let worstCase = "major.21"

  /// S1's bound on the interactions from opening Reference to a meaning.
  private static let interactionBudget = 3

  /// Far enough to turn the Crown past the end of any group's list, in
  /// whole rotations of the Crown. Measured on CI (PR #172, runs
  /// 49030149287 and 49039154318), one rotation carries the Major Arcana's
  /// list 10 to 13 cards on watchOS 26 and 27, so four carry it at least 40,
  /// about twice the 21 steps to its last card. `rotateDigitalCrown` returns
  /// only once the turn has run (11.5 s or more), and the wait for the card
  /// starts then: on passing runs it was hittable 0.1 to 0.4 s later.
  private static let crownToTheEnd: CGFloat = 4

  /// The height, in points, of a meaning's heading and first line of text.
  private static let firstLine: CGFloat = 40

  /// Launches the app with every setting pinned off, and swipes from Draw to
  /// Reference.
  @MainActor
  private func openReference() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = XCUIApplication.settingsOff
    app.launch()
    XCTAssertTrue(app.wait(for: .runningForeground, timeout: Self.timeout))
    let drawButton = app.buttons["draw.button"]
    XCTAssertTrue(drawButton.waitForExistence(timeout: Self.timeout), "the app should open on Draw")
    app.spendFirstTouch()
    XCTAssertTrue(drawButton.isHittable, "the first-touch tap should leave Draw on screen and hittable")

    app.swipeRight()
    // `exists` can be true for a neighbouring page, so reaching Reference is
    // checked with `isHittable` (#89).
    let majors = app.buttons["reference.group.major"]
    XCTAssertTrue(majors.waitForExistence(timeout: Self.timeout), "Reference should list the deck's groups")
    XCTAssertTrue(waitUntilHittable(majors), "Reference should be on screen")
    return app
  }

  /// Goes back to Reference's first page, which now lists the card just
  /// viewed under its recents section.
  @MainActor
  private func showsTheCardViewed(in app: XCUIApplication) {
    let groups = app.buttons["reference.group.major"]
    for _ in 0 ..< 2 where !groups.isHittable {
      app.navigationBars.buttons.firstMatch.tap()
      _ = waitUntilHittable(groups)
    }
    let recent = app.buttons["reference.recent.\(Self.worstCase)"]
    XCTAssertTrue(recent.waitForExistence(timeout: Self.timeout), "the card viewed should be listed as recent")
    XCTAssertTrue(
      app.staticTexts["reference.recents"].exists,
      "the recents heading should carry its identifier, or its absence at launch proves nothing",
    )
    keepScreenshot(of: app, named: "S1, Reference with the card viewed")
  }

  /// Whether `element`'s top lies on screen, with room below it for its
  /// first line: it is on screen, not merely in the tree below the fold.
  @MainActor
  private func isOnScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
    let frame = element.frame
    let screen = app.frame
    return frame.minY >= screen.minY && frame.minY + Self.firstLine <= screen.maxY && frame.height > 0
  }

  /// Waits until `element` is hittable, and answers whether it became so.
  @MainActor
  private func waitUntilHittable(_ element: XCUIElement) -> Bool {
    let hittable = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: element)
    return XCTWaiter().wait(for: [hittable], timeout: Self.timeout) == .completed
  }

  /// Keeps `text` in the test results, pass or fail: the frames S1 measured,
  /// on whichever watch it ran.
  @MainActor
  private func keep(_ text: String, named name: String) {
    let attachment = XCTAttachment(string: text)
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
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
