import SwiftUI
import Testing
@testable import DesignSystem

/// The draw stage and the gradient lay out in every stage, with and without
/// a deck's colours, so no layout path is left unbuilt.
@MainActor
struct DrawStageTests {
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
}
