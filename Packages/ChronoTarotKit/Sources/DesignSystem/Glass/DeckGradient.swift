public import SwiftUI

/// The slow gradient in the deck's colours behind the draw orb (docs/SPEC.md
/// 6.3): a `MeshGradient` whose points drift over ``Motion/gradientPeriod``.
///
/// It is decoration: hidden from VoiceOver and never hit, so it takes no tap
/// from a control. Whenever `isAnimating` is false it freezes where it is,
/// and carries on from there when it is true again, so a pause never moves
/// it (UX-6, re: #152). It rests on its even grid under Reduce Motion, which
/// stops ambient motion, and in Always On while the screen is dimmed (#30).
/// With no stops it draws nothing.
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
    let isResting = MeshDrift.rests(reduceMotion: reduceMotion, isLuminanceReduced: isLuminanceReduced)
    let isDrifting = isAnimating && !isResting
    if !colors.isEmpty {
      TimelineView(.animation(minimumInterval: Motion.gradientFrameInterval, paused: !isDrifting)) { context in
        let time = context.date.timeIntervalSinceReferenceDate
        MeshGradient(
          width: MeshDrift.columns,
          height: MeshDrift.rows,
          points: MeshDrift.points(of: drift, at: time, isResting: isResting),
          colors: colors,
        )
        // The drift pauses at the timeline's last frame, which is what the
        // wearer sees, and its run resumes from the first frame after.
        .onChange(of: isDrifting, initial: true) {
          if isDrifting {
            drift.resume()
          } else {
            drift.pause(at: time)
          }
        }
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
