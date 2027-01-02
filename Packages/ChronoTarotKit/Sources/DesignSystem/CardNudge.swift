public import SwiftUI

public extension View {
  /// Bounces what is ``nudged()`` in this view each time `count` rises, a few
  /// times up and down by ``Motion``'s tokens, to show that it can be
  /// scrolled. Nothing is lifted unless `isOn`, so turning it off mid-bounce
  /// sets the card down at once. Nothing moves with Reduce Motion (UX-2) or in
  /// Always On (UX-6).
  func nudges(_ count: Int, isOn: Bool) -> some View {
    modifier(CardNudge(count: count, isOn: isOn))
  }

  /// Lifts this view with the bounce of the ``nudges(_:isOn:)`` around it. It
  /// keeps its place in the layout. A control does this to its label, inside
  /// its content shape, so what the wearer can touch never moves.
  func nudged() -> some View {
    modifier(NudgedLift())
  }
}

extension EnvironmentValues {
  /// How far up the card is lifted now, in points.
  @Entry var nudgeLift = 0.0
}

// MARK: - CardNudge

/// The bounce behind ``SwiftUICore/View/nudges(_:isOn:)``. The lift is handed
/// down rather than applied here, so a hint that comes in as the bounce begins
/// is lifted with the card, and a control can keep its hit target still.
struct CardNudge: ViewModifier {
  // MARK: Internal

  let count: Int
  let isOn: Bool

  func body(content: Content) -> some View {
    content.keyframeAnimator(initialValue: 0.0, trigger: count) { [isLifted] view, lift in
      view.environment(\.nudgeLift, isLifted ? lift : 0)
    } keyframes: { _ in
      KeyframeTrack {
        Self.bounce(Motion.nudgeLifts[0])
        Self.bounce(Motion.nudgeLifts[1])
        Self.bounce(Motion.nudgeLifts[2])
      }
    }
  }

  /// Whether the bounce lifts anything.
  nonisolated static func lifts(isOn: Bool, reduceMotion: Bool, isLuminanceReduced: Bool) -> Bool {
    isOn && !reduceMotion && !isLuminanceReduced
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  private var isLifted: Bool {
    Self.lifts(isOn: isOn, reduceMotion: reduceMotion, isLuminanceReduced: isLuminanceReduced)
  }

  /// One bounce, `lift` points up and back down.
  @KeyframeTrackContentBuilder<Double>
  private static func bounce(_ lift: Double) -> some KeyframeTrackContent<Double> {
    CubicKeyframe(lift, duration: Motion.seconds(Motion.nudgeBeat))
    CubicKeyframe(0, duration: Motion.seconds(Motion.nudgeBeat))
  }
}
