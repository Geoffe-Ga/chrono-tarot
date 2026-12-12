public import SwiftUI

/// The slow gradient in the deck's colours behind the draw orb (docs/SPEC.md
/// 6.3): a `MeshGradient` whose points drift over ``Motion/gradientPeriod``.
///
/// It is decoration: hidden from VoiceOver and never hit, so it takes no tap
/// from a control. It rests under Reduce Motion, which stops ambient motion,
/// and whenever `isAnimating` is false, the input Always On drives (#30,
/// UX-6). With no stops it draws nothing.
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
    let isDrifting = isAnimating && !reduceMotion
    if !colors.isEmpty {
      TimelineView(.animation(minimumInterval: Motion.gradientFrameInterval, paused: !isDrifting)) { context in
        MeshGradient(
          width: MeshDrift.columns,
          height: MeshDrift.rows,
          points: MeshDrift.points(at: context.date.timeIntervalSinceReferenceDate, isDrifting: isDrifting),
          colors: colors,
        )
      }
      .ignoresSafeArea()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    }
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
