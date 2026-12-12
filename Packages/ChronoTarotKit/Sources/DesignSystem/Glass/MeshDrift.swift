import Foundation
import SwiftUI

/// The mesh of the gradient behind the draw orb: where its points lie at a
/// moment of the drift, and which deck colour each one takes (docs/SPEC.md
/// 6.3, assumed defaults on #28).
///
/// The drift is a pure function of the time, with no randomness (RNG-1): each
/// point circles its place on an even grid, a little out of step with the
/// others, once every ``Motion/gradientPeriod``. Corners stay put and edge
/// points slide only along their edge, so the mesh always fills its frame.
enum MeshDrift {
  // MARK: Internal

  /// The mesh's columns.
  static let columns = 3

  /// The mesh's rows.
  static let rows = 3

  /// How far a point strays from its place, in unit space: a small drift.
  static let amplitude = 0.08

  /// Whether the mesh rests on its even grid rather than drifting: under
  /// Reduce Motion, which stops ambient motion. Nothing else rests it: a
  /// pause, Always On included, freezes it where it is (``DriftTime``,
  /// UX-6, re: #152).
  static func rests(reduceMotion: Bool) -> Bool {
    reduceMotion
  }

  /// Whether the mesh drifts: while its caller animates it, Reduce Motion is
  /// off, the screen is lit, and the app is active. In Always On, while the
  /// screen is dimmed, it freezes on the frame it dimmed on (UX-6, #30).
  /// With Always On off it freezes as the wrist drops, which makes the app
  /// inactive, and stays frozen in the background, so on waking it carries
  /// on from where it was rather than from wherever the time has got to
  /// (re: #160).
  static func drifts(
    isAnimating: Bool,
    reduceMotion: Bool,
    isLuminanceReduced: Bool,
    scenePhase: ScenePhase,
  ) -> Bool {
    isAnimating && !rests(reduceMotion: reduceMotion) && !isLuminanceReduced && scenePhase == .active
  }

  /// The points, row by row, at `time` on `drift`: frozen where they were
  /// while the drift is paused, or at rest on the even grid if `isResting`.
  static func points(of drift: DriftTime, at time: Double, isResting: Bool) -> [SIMD2<Float>] {
    points(at: drift.seconds(at: time), isResting: isResting)
  }

  /// The points, row by row, `seconds` into the drift, or at rest on the even
  /// grid if `isResting`.
  static func points(at seconds: Double, isResting: Bool) -> [SIMD2<Float>] {
    let period = Motion.seconds(Motion.gradientPeriod)
    return (0 ..< rows * columns).map { index in
      let column = index % columns
      let row = index / columns
      let rest = SIMD2(Double(column) / Double(columns - 1), Double(row) / Double(rows - 1))
      guard !isResting else {
        return SIMD2<Float>(rest)
      }

      let angle = 2 * Double.pi * (seconds / period + Double(index) / Double(rows * columns))
      // A point on the left or right edge never moves sideways, and one on
      // the top or bottom edge never moves up or down.
      let offset = SIMD2(
        isInner(column, of: columns) ? amplitude * Foundation.sin(angle) : 0,
        isInner(row, of: rows) ? amplitude * Foundation.cos(angle) : 0,
      )
      return SIMD2<Float>(rest + offset)
    }
  }

  /// The colour of each point, row by row: `stops` repeated in order, so one
  /// stop is a flat field. No stops, no colours.
  static func colors(_ stops: [DeckTint]) -> [DeckTint] {
    guard !stops.isEmpty else {
      return []
    }

    return (0 ..< rows * columns).map { stops[$0 % stops.count] }
  }

  // MARK: Private

  /// Whether `position` is inside the grid's `count` positions, not on an
  /// edge.
  private static func isInner(_ position: Int, of count: Int) -> Bool {
    position != 0 && position != count - 1
  }
}
