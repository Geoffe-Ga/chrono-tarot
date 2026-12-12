import Foundation
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

/// Every view of the Draw area lays out in every phase of the reveal and for
/// every destination, so no layout path is left unbuilt (QE-9).
@MainActor
struct DrawViewTests {
  // MARK: Internal

  @Test
  func `the draw view lays out the orb morphing, the card turning over, revealed, and put away`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    #expect(model.phase == .morphing)
    _ = DrawView(model: model) { EmptyView() }.body
    model.phase = .revealing
    _ = DrawView(model: model) { EmptyView() }.body
    await model.finishReveal()
    #expect(model.phase == .revealed)
    _ = DrawView(model: model) { EmptyView() }.body
    model.showInfo()
    _ = DrawView(model: model) { EmptyView() }.body
    model.returnToDrawControl()
    #expect(model.phase == .idle)
    _ = DrawView(model: model) { EmptyView() }.body
  }

  /// SwiftUI gives a modifier on a conditional view to each branch, so a task
  /// hung on a screen of the switch would start again each time the screen
  /// swaps, as it does between the draw control and the turning card. Every
  /// task and the sheet must hang on the stack in `body`, and nowhere else.
  @Test
  func `every task and the sheet hang on the stack around the screens, not on a screen`() throws {
    let source = try String(contentsOf: Self.viewSource, encoding: .utf8)
    let bodyStart = try #require(source.range(of: "  public var body: some View {"))
    let bodyEnd = try #require(source.range(of: "\n  }\n", range: bodyStart.upperBound ..< source.endIndex))
    let body = String(source[bodyStart.lowerBound ..< bodyEnd.upperBound])
    #expect(body.contains("ZStack { content(screen) }"))
    for modifier in [".task(", ".sheet("] {
      let inBody = body.components(separatedBy: modifier).count - 1
      let inFile = source.components(separatedBy: modifier).count - 1
      #expect(inBody > 0, "\(modifier) should be in body")
      #expect(inBody == inFile, "every \(modifier) must hang on the stack in body, never on a screen")
    }
  }

  @Test
  func `every destination lays out its sheet`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    let detail = try #require(model.destination)
    model.showSettings()
    let settings = try #require(model.destination)
    let view = DrawView(model: model) { EmptyView() }
    for destination in [detail, settings] {
      _ = view.detailSheet(for: destination)
      switch destination {
      case let .cardDetail(card):
        _ = CardDetailView(detail: card, done: model.dismissDetail).body
      case .settings:
        #expect(destination == .settings)
      }
    }
  }

  @Test
  func `the draw view lays out a reversed card, turning and revealed, and a quick reveal`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    for _ in 0 ..< 10 where model.revealedCard?.orientation != .reversed {
      model.returnToDrawControl()
      await model.draw()
    }
    #expect(model.revealedCard?.orientation == .reversed)
    #expect(model.phase == .revealed)
    _ = DrawView(model: model) { EmptyView() }.body
  }

  // MARK: Private

  /// DrawView's source, as written in the repository.
  private static let viewSource = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")
}
