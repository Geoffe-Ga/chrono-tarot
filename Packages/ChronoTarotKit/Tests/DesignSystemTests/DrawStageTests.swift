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
        prompt: Text(verbatim: "prompt"),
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
  /// tell, so each application is pinned in the source, outside comments
  /// (re: #149, #152).
  @Test(arguments: [
    // OrbStageFit's room for the orb: without it the stage never falls back
    // to scrolling.
    ("Glass/DrawStage.swift", ".frame(minHeight: fit.minimumOrbHeight)"),
    // The opaque surface's edge, which reaches 3:1 against the screen.
    ("Glass/StageSurface.swift", "shape.strokeBorder(edge.color, lineWidth: edge.width)"),
    // Always On's say in the finish: glass stops answering touch when dim.
    ("Glass/StageSurface.swift", "isLuminanceReduced: isLuminanceReduced,"),
    // A reversed card's art, turned a half turn in card detail.
    ("CardFace.swift", ".rotationEffect(.degrees(Self.planeRotation(isReversed: isReversed)))"),
    // The gradient rests under Reduce Motion and in Always On.
    ("Glass/DeckGradient.swift", "MeshDrift.rests(reduceMotion: reduceMotion, isLuminanceReduced: isLuminanceReduced)"),
    // It draws the drift's points, frozen while paused.
    ("Glass/DeckGradient.swift", "points: MeshDrift.points(of: drift, at: time, isResting: isResting),"),
    // It pauses the drift when it stops, and resumes it when it starts.
    ("Glass/DeckGradient.swift", "drift.pause(at: time)"),
    ("Glass/DeckGradient.swift", "drift.resume()"),
    // And anchors a resumed run at its first frame.
    ("Glass/DeckGradient.swift", "drift.noteFrame(at: time)"),
  ])
  func `the views apply what the tests decide`(file: String, application: String) throws {
    let source = try String(contentsOf: Self.sources.appending(path: file), encoding: .utf8)
    let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
    #expect(code.contains { $0.contains(application) }, "\(file) must apply \(application)")
  }

  // MARK: Private

  /// DesignSystem's sources, as written in the repository.
  private static let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/DesignSystem")
}
