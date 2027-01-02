import SwiftUI

/// What the draw orb does at rest to be noticed (docs/SPEC.md 6.3, #281): a
/// glimmer of light crosses it every ``Motion/glimmerPeriod``, and every
/// second one lets off a small burst of sparks.
///
/// It is a pure function of the time since it began, with no randomness
/// (RNG-1), and begins at rest, as it is whenever it does not play, so it
/// starts and stops with nothing on screen jumping into place.
struct OrbAttraction: Equatable {
  // MARK: Lifecycle

  /// The orb `seconds` after it began to draw the eye.
  init(at seconds: Double) {
    self.glimmer = Self.progress(
      at: seconds,
      start: Motion.glimmerRest,
      length: Motion.glimmer,
      period: Motion.glimmerPeriod,
    )
    self.burst = Self.progress(
      at: seconds,
      start: Motion.glimmerRest + Motion.glimmer,
      length: Motion.burst,
      period: Motion.burstPeriod,
    )
  }

  // MARK: Internal

  /// How far the glimmer has crossed the orb, from 0 to 1, or `nil` between
  /// two.
  let glimmer: Double?

  /// How far the sparks have flown, from 0 to 1, or `nil` between two
  /// bursts.
  let burst: Double?

  /// Whether the orb draws the eye: while its caller wants it to, and under
  /// the conditions the gradient behind it drifts under. So not with Reduce
  /// Motion on, in Always On, or while the app is not active (UX-2, UX-6).
  static func plays(
    isWanted: Bool,
    reduceMotion: Bool,
    isLuminanceReduced: Bool,
    scenePhase: ScenePhase,
  ) -> Bool {
    MeshDrift.drifts(
      isAnimating: isWanted,
      reduceMotion: reduceMotion,
      isLuminanceReduced: isLuminanceReduced,
      scenePhase: scenePhase,
    )
  }

  // MARK: Private

  /// How far along, at `seconds`, is something that takes `length` and first
  /// happens at `start`, then once every `period`; `nil` while it does not
  /// happen.
  private static func progress(at seconds: Double, start: Duration, length: Duration, period: Duration) -> Double? {
    let since = seconds.truncatingRemainder(dividingBy: Motion.seconds(period)) - Motion.seconds(start)
    let share = since / Motion.seconds(length)
    return (0 ..< 1).contains(share) ? share : nil
  }
}
