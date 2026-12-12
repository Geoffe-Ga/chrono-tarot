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
      model.focusedCard = row.position
    }
    #expect(model.focusedCard == model.rows(in: .major)[3].position)
    #expect(model.stepFeedback == 3)
  }

  @Test
  func `opening a group starts its list with no card in focus, so its first card plays no detent`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.focusedCard = try Self.position("major.01")
    #expect(model.stepFeedback == 1)
    model.path = []
    model.open(.cups)
    #expect(model.focusedCard == nil)
    model.focusedCard = try Self.position("cups.01")
    #expect(model.stepFeedback == 1, "the new list settling on its first card is not a step")
  }

  @Test
  func `a step only moves focus: it opens nothing and records no card as viewed`() async throws {
    let recents = InMemorySettingsStore()
    let model = try await ReferenceModels.loaded(recents: recents)
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.focusedCard = try Self.position("major.01")
    #expect(model.path == [.group(.major)])
    #expect(model.recentRows.isEmpty)
    await model.saveRecents()
    #expect(await recents.list(.recentCards).isEmpty)
  }

  @Test
  func `no detent plays while the screen is dimmed in Always On`() async throws {
    let model = try await ReferenceModels.loaded()
    model.open(.major)
    model.focusedCard = try Self.position("major.00")
    model.noteAlwaysOn(true)
    model.focusedCard = try Self.position("major.01")
    #expect(model.stepFeedback == 0)
    model.noteAlwaysOn(false)
    model.focusedCard = try Self.position("major.02")
    #expect(model.stepFeedback == 1)
  }

  @Test(arguments: [true, false])
  func `the Reference page tells its model whether the screen is dimmed in Always On`(isDimmed: Bool) async throws {
    let model = try await ReferenceModels.loaded()
    model.noteAlwaysOn(!isDimmed)
    let page = ReferenceView(model: model).environment(\.isLuminanceReduced, isDimmed)
    _ = Rendered.size(of: page, width: 208, height: 248)
    #expect(model.isAlwaysOn == isDimmed)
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
