import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The draw stage and the gradient lay out in every stage, with and without
/// a deck's colours, so no layout path is left unbuilt; and the views apply
/// the values the other tests decide, which building a body cannot check.
@MainActor
struct DrawStageTests {
  // MARK: Internal

  @Test(arguments: [DrawStagePhase.orb, .outline, .card])
  func `the stage lays out each phase, tinted and neutral`(phase: DrawStagePhase) {
    for tint in [DeckTint(red: 0xC9, green: 0xA2, blue: 0x27), nil] {
      let stage = DrawStage(
        phase: phase,
        tint: tint,
        foreground: .dark,
        orb: OrbAction(label: Text(verbatim: "Draw"), identifier: "draw.button") {
          // A layout test draws nothing.
        },
        prompt: { fit in Text(verbatim: fit.showsPrompt ? "prompt" : "name") },
        card: Color.clear,
      )
      _ = stage.body
    }
  }

  @Test
  func `the gradient lays out with and without stops, drifting or paused`() {
    for stops in [[], [DeckTint(red: 1, green: 2, blue: 3)]] {
      for isAnimating in [true, false] {
        _ = DeckGradient(stops: stops, isAnimating: isAnimating).body
      }
    }
  }

  /// The card turning over shows its face upright, whatever the card:
  /// TurningCard turns a reversed card a half turn in its own plane, so a
  /// face turned too would make a full turn and land upright (re: #149).
  @Test(arguments: [false, true])
  func `the turning card's face is always upright, so a reversed card turns only once`(isReversed: Bool) {
    let turn = CardTurn(
      imageURL: URL(fileURLWithPath: "/card.png"),
      aspectRatio: 0.6,
      isReversed: isReversed,
      startsFaceUp: false,
      art: CardArtLoader(),
    )
    #expect(!turn.face.isReversed)
    _ = turn.body
  }

  /// Each value below is decided, and tested, elsewhere; the view must apply
  /// it, or the decision changes nothing on screen. Building a body cannot
  /// tell, so each application is pinned in the source as a whole line of
  /// code, so nothing can be added to it unseen (re: #149, #152).
  @Test(arguments: [
    // OrbStageFit's room for the orb: without it the stage never falls back
    // to scrolling.
    ("Glass/DrawStage.swift", ".frame(minHeight: fit.minimumOrbHeight)"),
    // Each layout's own gaps and words: without them every layout asks for
    // the same height, and the shorter ones are never taken (#175).
    ("Glass/DrawStage.swift", "VStack(spacing: fit.spacing) {"),
    ("Glass/DrawStage.swift", "prompt(fit)"),
    // The opaque surface's edge, which reaches 3:1 against the screen.
    ("Glass/StageSurface.swift", "shape.strokeBorder(edge.color, lineWidth: edge.width)"),
    // Always On's say in the finish: glass stops answering touch when dim.
    ("Glass/StageSurface.swift", "isLuminanceReduced: isLuminanceReduced,"),
    // A reversed card's art, turned a half turn in card detail.
    ("CardFace.swift", ".rotationEffect(.degrees(Self.planeRotation(isReversed: isReversed)))"),
    // The gradient rests under Reduce Motion alone.
    ("Glass/DeckGradient.swift", "let isResting = MeshDrift.rests(reduceMotion: reduceMotion)"),
    // It drifts as MeshDrift decides, freezing in Always On on the frame
    // the screen dims.
    ("Glass/DeckGradient.swift", "let isDrifting = MeshDrift.drifts("),
    ("Glass/DeckGradient.swift", "isLuminanceReduced: isLuminanceReduced,"),
    // And pausing while the app is inactive or in the background, so the
    // wrist dropping with Always On off freezes it too (re: #160).
    ("Glass/DeckGradient.swift", "scenePhase: scenePhase,"),
    ("Glass/DeckGradient.swift", "@Environment(\\.scenePhase) private var scenePhase"),
    // It draws the drift's points, frozen while paused.
    ("Glass/DeckGradient.swift", "points: MeshDrift.points(of: drift, at: time, isResting: isResting),"),
    // It reports whether it drifts, its first state included, so a gradient
    // first shown paused holds where it first drew.
    (
      "Glass/DeckGradient.swift",
      ".onChange(of: isDrifting, initial: true) { drift.note(isDrifting: isDrifting, at: time) }",
    ),
    // And anchors a resumed run at its first frame.
    ("Glass/DeckGradient.swift", "drift.noteFrame(at: time)"),
  ])
  func `the views apply what the tests decide`(file: String, application: String) throws {
    #expect(try Self.lines(of: file).contains(application), "\(file) must apply \(application), as a line of its own")
  }

  /// Both of the stage's layouts, the one with the orb in the height left
  /// and the scrolling one, set the words and the orb at the layout's own
  /// gap and give the words the layout they are in. A layout that ignored
  /// either would ask `ViewThatFits` for the wrong height (#175).
  @Test
  func `every layout of the stage lays out the words and the orb as the layout says`() throws {
    let lines = try Self.lines(of: "Glass/DrawStage.swift")
    #expect(lines.count { $0 == "VStack(spacing: fit.spacing) {" } == 2)
    #expect(lines.count { $0 == "prompt(fit)" } == 2)
  }

  /// The scrolling layout opens at its top: the orb, whole, and the beginning
  /// of the words under it. With the words first, a page that opens at the
  /// orb shows only how they end, such as "a card" of the prompt (re: #58).
  @Test
  func `the scrolling layout puts the orb first and opens at its top`() throws {
    let lines = try Self.lines(of: "Glass/DrawStage.swift")
    let scrolling = try #require(Repository.block(startingWith: "if fit.scrolls {", in: lines))
    let orb = try #require(scrolling.firstIndex { $0.hasPrefix("orbButton(") })
    let words = try #require(scrolling.firstIndex(of: "prompt(fit)"))
    #expect(orb < words)
    #expect(!lines.contains { $0.contains("defaultScrollAnchor") })
  }

  // MARK: Private

  /// The trimmed lines of the DesignSystem source `file`.
  private static func lines(of file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/\(file)")
  }
}
