import Foundation
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// In a group, the Digital Crown steps card to card with a detent (UX-4,
/// UX-5). The list binds its scroll position to the model's focused card,
/// and the model decides when the detent plays (ARCH-12).
@MainActor
struct ReferenceCrownTests {
  // MARK: Internal

  @Test
  func `stepping through a group's cards plays one detent for each card after the first`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    for row in model.rows(in: .major).prefix(4) {
      model.moveFocus(to: row.position, isAlwaysOn: false)
    }
    #expect(model.focusedCard == model.rows(in: .major)[3].position)
    #expect(model.stepFeedback == 3)
  }

  @Test
  func `opening a group starts its list with no card in focus, so its first card plays no detent`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    try model.moveFocus(to: Self.position("major.00"), isAlwaysOn: false)
    try model.moveFocus(to: Self.position("major.01"), isAlwaysOn: false)
    #expect(model.stepFeedback == 1)
    model.path = []
    model.open(.cups)
    #expect(model.focusedCard == nil)
    #expect(model.stepFeedback == 1, "the count runs on, so its next change is always a new detent")
    try model.moveFocus(to: Self.position("cups.01"), isAlwaysOn: false)
    #expect(model.stepFeedback == 1, "the new list settling on its first card is not a step")
  }

  @Test
  func `a step only moves focus: it opens nothing and records no card as viewed`() async throws {
    let recents = InMemorySettingsStore()
    let model = try await ReferenceModels.loaded(recents: recents)
    model.open(.major)
    try model.moveFocus(to: Self.position("major.00"), isAlwaysOn: false)
    try model.moveFocus(to: Self.position("major.01"), isAlwaysOn: false)
    #expect(model.path == [.group(.major)])
    #expect(model.recentRows.isEmpty)
    await model.saveRecents()
    #expect(await recents.list(.recentCards).isEmpty)
  }

  /// The list's binding hands each move the dimming the page read, so the
  /// decision needs no view drawn and no environment change observed.
  @Test
  func `no detent plays for a move while the screen is dimmed in Always On`() async throws {
    let model = try await ReferenceModels.loaded()
    let page = ReferenceView(model: model)
    model.open(.major)
    page.focusBinding(isAlwaysOn: false).wrappedValue = try Self.position("major.00")
    page.focusBinding(isAlwaysOn: true).wrappedValue = try Self.position("major.01")
    #expect(model.stepFeedback == 0)
    #expect(page.focusBinding(isAlwaysOn: true).wrappedValue == model.focusedCard)
    #expect(try model.focusedCard == Self.position("major.01"), "a dimmed move still moves focus")
    page.focusBinding(isAlwaysOn: false).wrappedValue = try Self.position("major.02")
    #expect(model.stepFeedback == 1)
  }

  /// The page reads the dimming from its environment and hands it to the
  /// list's binding, which carries it to each move. Pinned in the source:
  /// drawing the page off screen to observe it hung the watchOS 27 test run.
  @Test
  func `the page hands the list the dimming it reads from its environment`() throws {
    let source = try Self.source(of: "ReferenceView.swift")
    #expect(source.contains("@Environment(\\.isLuminanceReduced) private var isLuminanceReduced"))
    #expect(source.contains("focus: focusBinding(isAlwaysOn: isLuminanceReduced),"))
    #expect(source.components(separatedBy: "focusBinding(isAlwaysOn:").count == 3, "declared once, used once")
  }

  @Test
  func `the group's list lays out, and plays the detent once, on the list, never on a row`() throws {
    let source = try Self.source(of: "ReferenceCardList.swift")
    #expect(source.components(separatedBy: ".sensoryFeedback(").count == 2)
    #expect(source.contains(".sensoryFeedback(Haptics.step, trigger: stepFeedback)"))
    #expect(try !Self.source(of: "ReferenceCardRowView.swift").contains(".sensoryFeedback("))
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }

  /// The text of a ReferenceFeature source file.
  private static func source(of file: String) throws -> String {
    let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/ReferenceFeature")
    return try String(contentsOf: sources.appending(path: file), encoding: .utf8)
  }
}
