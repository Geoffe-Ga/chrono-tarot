import Foundation
import Settings
import SwiftUI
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
    let model = try DrawModels.fixture(journal: FailingJournalStore(), turnClock: InterruptedClock())
    await model.draw()
    #expect(model.phase == .morphing)
    _ = DrawView(model: model) { EmptyView() }.body
    await model.finishReveal()
    #expect(model.phase == .revealing)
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
  /// task, the sheet, the haptics and the Always On reading must hang on the
  /// stack in `body`, and nowhere else: a haptic hung on the draw control
  /// would leave with it before the card lands.
  @Test
  func `every task and the sheet hang on the stack around the screens, not on a screen`() throws {
    let source = try String(contentsOf: Self.viewSource, encoding: .utf8)
    let bodyStart = try #require(source.range(of: "  public var body: some View {"))
    let bodyEnd = try #require(source.range(of: "\n  }\n", range: bodyStart.upperBound ..< source.endIndex))
    let body = String(source[bodyStart.lowerBound ..< bodyEnd.upperBound])
    // The note editor's sheet hangs on card detail, inside Draw's own sheet,
    // so closing it returns to detail; it is no screen of the switch.
    let detailStart = try #require(source.range(of: "  func detailSheet("))
    let detailEnd = try #require(source.range(of: "\n  }\n", range: detailStart.upperBound ..< source.endIndex))
    let outsideDetail = source.replacingCharacters(in: detailStart.lowerBound ..< detailEnd.upperBound, with: "")
    #expect(body.contains("ZStack { content(screen) }"))
    for modifier in [".task(", ".sheet(", ".sensoryFeedback(", ".onChange("] {
      let inBody = body.components(separatedBy: modifier).count - 1
      let inFile = outsideDetail.components(separatedBy: modifier).count - 1
      #expect(inBody > 0, "\(modifier) should be in body")
      #expect(inBody == inFile, "every \(modifier) must hang on the stack in body, never on a screen")
    }
  }

  /// Each haptic is a DesignSystem token played on the model's counter for
  /// it, and DrawFeature names no haptic of its own (DS-7, UX-5).
  @Test
  func `the draw view plays the haptic tokens on the model's counters, and names no haptic itself`() throws {
    let source = try String(contentsOf: Self.viewSource, encoding: .utf8)
    #expect(source.contains(".sensoryFeedback(Haptics.draw, trigger: model.drawFeedback)"))
    #expect(source.contains(".sensoryFeedback(Haptics.reveal, trigger: model.revealFeedback)"))
    #expect(source.contains(".sensoryFeedback(Haptics.failed, trigger: model.unsavedDraws)"))
    let feature = Self.viewSource.deletingLastPathComponent()
    for file in try FileManager.default.contentsOfDirectory(at: feature, includingPropertiesForKeys: nil)
      where file.pathExtension == "swift"
    {
      let text = try String(contentsOf: file, encoding: .utf8)
      // The type may be named, to hold a token
      // (`SensoryFeedback? = Haptics.draw`); a member of it, or a literal
      // typed as it, is a haptic of the feature's own (#143).
      for literal in ["SensoryFeedback.", "SensoryFeedback = .", "SensoryFeedback? = ."] {
        #expect(!text.contains(literal), "\(file.lastPathComponent) names a haptic: use a Haptics token")
      }
      #expect(!text.contains(".sensoryFeedback(."), "\(file.lastPathComponent) plays a literal haptic")
    }
  }

  /// The haptics are the same under Reduce Motion (UX-2, UX-5; re: #137).
  /// Reduce Motion changes only how things move, and is read only by
  /// DesignSystem's views that move them, none of which plays a haptic. The
  /// haptics play on the model's counters, from a feature that never reads
  /// Reduce Motion, so no setting of it can add, drop or change one.
  ///
  /// Only code counts, not comments, which may name either: a file reads
  /// Reduce Motion through its environment key path, and plays a haptic
  /// through `sensoryFeedback` (re: #152).
  @Test
  func `under Reduce Motion the draw moves differently but plays the same haptics`() throws {
    let packageSources = Self.viewSource.deletingLastPathComponent().deletingLastPathComponent()
    let feature = try Self.swiftFiles(in: packageSources.appending(path: "DrawFeature"))
    #expect(!feature.isEmpty)
    for (name, code) in feature {
      #expect(!code.contains(Self.readsReduceMotion), "\(name) reads Reduce Motion beside the haptics it plays")
    }
    let package = try Self.swiftFiles(in: packageSources)
    let readers = package.filter { $0.code.contains(Self.readsReduceMotion) }
    let players = package.filter { $0.code.contains(".sensoryFeedback(") }.map(\.name)
    #expect(!readers.isEmpty, "DesignSystem's moving views read Reduce Motion")
    #expect(players.contains("DrawView.swift"), "DrawView plays the draw's haptics")
    for (name, code) in readers {
      #expect(!code.contains(".sensoryFeedback("), "\(name) plays a haptic beside the Reduce Motion it reads")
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
        _ = CardDetailView(detail: card, note: nil, editNote: nil, done: model.dismissDetail).body
      case .settings:
        #expect(destination == .settings)
      }
    }
  }

  @Test
  func `the draw view lays out a reversed card as the orb morphs, as it turns over, and revealed`() async throws {
    let model = try DrawModels.fixture(
      settings: InMemorySettingsStore(on: [.reversals]),
      turnClock: InterruptedClock(),
    )
    _ = try await DrawModels.firstReversed(by: model)
    #expect(model.phase == .morphing)
    _ = DrawView(model: model) { EmptyView() }.body
    await model.finishReveal()
    #expect(model.phase == .revealing)
    let turning = try #require(RevealScreen(model: model))
    #expect(turning.isReversed)
    #expect(!turning.showsReversedLabel, "the label waits until the card is face up")
    _ = DrawView(model: model) { EmptyView() }.body
    await model.finishReveal()
    #expect(model.phase == .revealed)
    let revealed = try #require(RevealScreen(model: model))
    #expect(revealed.showsReversedLabel)
    _ = DrawView(model: model) { EmptyView() }.body
  }

  @Test
  func `the draw view lays out a reversed card under quick reveal, which shows it revealed at once`() async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    _ = try await DrawModels.firstReversed(by: model)
    #expect(model.phase == .revealed, "quick reveal skips the morph and the turn")
    let revealed = try #require(RevealScreen(model: model))
    #expect(revealed.showsReversedLabel)
    _ = DrawView(model: model) { EmptyView() }.body
  }

  /// The overlay over the card lays out the not-saved notice and its foot,
  /// side by side and stacked, with the reversed label and the info button
  /// in it (#121, #130).
  @Test(arguments: [CardFoot.beside, .stacked])
  func `the card's overlay lays out its notice and its foot, beside and stacked`(arrangement: CardFoot) async throws {
    let model = try DrawModels.fixture(settings: InMemorySettingsStore(on: [.reversals, .quickReveal]))
    _ = try await DrawModels.firstReversed(by: model)
    let revealed = try #require(RevealScreen(model: model))
    #expect(revealed.showsReversedLabel)
    #expect(revealed.showsInfoButton)
    _ = CardOverlay(reveal: revealed, showsNotSaved: true, foot: arrangement, showInfo: model.showInfo).body
  }

  // MARK: Private

  /// DrawView's source, as written in the repository.
  private static let viewSource = Repository.root
    .appending(path: "Packages/ChronoTarotKit/Sources/DrawFeature/DrawView.swift")

  /// How a view reads Reduce Motion: its environment key path.
  private static let readsReduceMotion = "\\.accessibilityReduceMotion"

  /// The name and code of every Swift file under `directory`, at any depth:
  /// its lines that are not comments.
  private static func swiftFiles(in directory: URL) throws -> [(name: String, code: String)] {
    let files = FileManager.default
      .enumerator(at: directory, includingPropertiesForKeys: nil)?
      .compactMap { $0 as? URL }
      .filter { $0.pathExtension == "swift" } ?? []
    return try files.map { file in
      let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
      let code = lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
      return (file.lastPathComponent, code.joined(separator: "\n"))
    }
  }
}
