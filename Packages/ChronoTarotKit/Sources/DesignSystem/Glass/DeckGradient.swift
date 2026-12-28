public import SwiftUI

/// The slow gradient in the deck's colours behind the draw orb (docs/SPEC.md
/// 6.3): a `MeshGradient` whose points drift over ``Motion/gradientPeriod``.
///
/// It is decoration: hidden from VoiceOver and never hit, so it takes no tap
/// from a control. Whenever `isAnimating` is false, in Always On while the
/// screen is dimmed, and while the app is not active, as when the wrist is
/// down with Always On off or the app is in the background, it freezes where
/// it is, and carries on from there when it drifts again, so a pause never
/// moves it (UX-6, #30, re: #152, #160). Always On and the scene's phase are
/// read here, from the environment, so the gradient freezes on the very
/// frame the screen dims or the app leaves the active state, not an update
/// later through its caller.
/// It rests on its even grid under Reduce Motion alone, which stops ambient
/// motion. With no stops it draws nothing.
public struct DeckGradient: View {
  // MARK: Lifecycle

  /// A gradient in `stops`, drifting while `isAnimating`.
  public init(stops: [DeckTint], isAnimating: Bool = true) {
    self.stops = stops
    self.isAnimating = isAnimating
  }

  // MARK: Public

  public var body: some View {
    let colors = MeshDrift.colors(stops).map(\.color)
    let isResting = MeshDrift.rests(reduceMotion: reduceMotion)
    let isDrifting = MeshDrift.drifts(
      isAnimating: isAnimating,
      reduceMotion: reduceMotion,
      isLuminanceReduced: isLuminanceReduced,
      scenePhase: scenePhase,
    )
    if !colors.isEmpty {
      TimelineView(.animation(minimumInterval: Motion.gradientFrameInterval, paused: !isDrifting)) { context in
        let time = context.date.timeIntervalSinceReferenceDate
        MeshGradient(
          width: MeshDrift.columns,
          height: MeshDrift.rows,
          points: MeshDrift.points(of: drift, at: time, isResting: isResting),
          colors: colors,
          // Straight mixes only, none lighter than the lighter of two
          // stops, so words that read on the stops read between them
          // (docs/adr/0040).
          smoothsColors: false,
        )
        // The drift pauses at the timeline's last frame, which is what the
        // wearer sees, and its run resumes from the first frame after. The
        // first state is reported too, so a gradient first shown paused
        // holds where it first drew.
        .onChange(of: isDrifting, initial: true) { drift.note(isDrifting: isDrifting, at: time) }
        // Written only when a run waits for its first frame, so a frame
        // does not change state, and draw again, for nothing.
        .onChange(of: time) {
          if drift.awaitsFrame {
            drift.noteFrame(at: time)
          }
        }
      }
      .ignoresSafeArea()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced
  @Environment(\.scenePhase) private var scenePhase
  @State private var drift = DriftTime()

  private let stops: [DeckTint]
  private let isAnimating: Bool
}

#Preview("Gradient, three stops") {
  DeckGradient(stops: [
    DeckTint(red: 0x1B, green: 0x10, blue: 0x30),
    DeckTint(red: 0x2A, green: 0x1B, blue: 0x5E),
    DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  ])
}

#Preview("Gradient, one stop, paused") {
  DeckGradient(stops: [DeckTint(red: 0x2A, green: 0x1B, blue: 0x5E)], isAnimating: false)
}
