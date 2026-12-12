import Foundation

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

  /// The points, row by row, `seconds` into the drift, or at rest on the even
  /// grid unless `isDrifting`.
  static func points(at seconds: Double, isDrifting: Bool) -> [SIMD2<Float>] {
    let period = Motion.seconds(Motion.gradientPeriod)
    return (0 ..< rows * columns).map { index in
      let column = index % columns
      let row = index / columns
      let rest = SIMD2(Double(column) / Double(columns - 1), Double(row) / Double(rows - 1))
      guard isDrifting else {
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
