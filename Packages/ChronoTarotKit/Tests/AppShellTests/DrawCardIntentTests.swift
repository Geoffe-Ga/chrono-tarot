import AppIntents
import Foundation
import Testing
@testable import AppShell

/// The stub "Draw a card" intent (#50): its name and its one fixed answer
/// come from AppShell's String Catalog, and running it answers without
/// drawing. The real draw is #51's (FR-SYS-1).
struct DrawCardIntentTests {
  @Test
  func `the intent is named for what it will do`() {
    #expect(DrawCardIntent.title.key == AppShellCopy.drawCardTitle.rawValue)
    #expect(String(localized: DrawCardIntent.title) == "Draw a card")
  }

  @Test
  func `the stub answers with one fixed line that sends the wearer to the app`() {
    #expect(DrawCardIntent.answer.key == AppShellCopy.drawCardAnswer.rawValue)
    #expect(String(localized: DrawCardIntent.answer) == "Open ChronoTarot to draw a card.")
  }

  @Test
  func `running the intent answers with that line`() {
    let result = DrawCardIntent().perform()
    #expect(String(describing: result).contains(AppShellCopy.drawCardAnswer.rawValue))
  }
}
