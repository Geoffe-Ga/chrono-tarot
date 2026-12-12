import Testing
@testable import DesignSystem

/// The slow gradient behind the orb (docs/SPEC.md 6.3): a 3×3 mesh in the
/// deck's colours whose points drift a little over a 20 second period, and
/// rest under Reduce Motion. A pause, Always On included, freezes them where they
/// are instead: DriftTimeTests'.
struct MeshDriftTests {
  // MARK: Internal

  @Test
  func `the mesh is three by three and drifts over the assumed 20 seconds`() {
    #expect(MeshDrift.columns == 3)
    #expect(MeshDrift.rows == 3)
    #expect(Motion.gradientPeriod == .seconds(20))
    #expect(MeshDrift.amplitude == 0.08)
  }

  /// A drift this slow moves a point at most about 0.025 of the screen a
  /// second, so 30 frames a second is smooth, and redrawing at the display's
  /// full rate would only spend the battery (NFR-3).
  @Test
  func `the gradient redraws at most 30 times a second`() {
    #expect(Motion.gradientFrameInterval == 1.0 / 30)
    let fastest = 2 * Double.pi * MeshDrift.amplitude / Motion.seconds(Motion.gradientPeriod)
    #expect(fastest * Motion.gradientFrameInterval < 0.001, "a point moves under a thousandth per frame")
  }

  @Test
  func `at rest the points lie on an even grid`() {
    #expect(MeshDrift.points(at: 7.3, isResting: true) == Self.grid)
    #expect(MeshDrift.points(at: 0, isResting: true) == Self.grid)
  }

  @Test(arguments: [0.0, 1.7, 5, 9.99, 13.2, 19.5])
  func `drifting points stay within the amplitude of the grid and inside the square`(seconds: Double) {
    let points = MeshDrift.points(at: seconds, isResting: false)
    #expect(points.count == 9)
    for (point, rest) in zip(points, Self.grid) {
      #expect(abs(point.x - rest.x) <= Float(MeshDrift.amplitude) + 1e-6)
      #expect(abs(point.y - rest.y) <= Float(MeshDrift.amplitude) + 1e-6)
      #expect((0 ... 1).contains(point.x) && (0 ... 1).contains(point.y))
    }
  }

  @Test(arguments: [0.0, 3.1, 11])
  func `corners stay put and edge points slide only along their edge, so the mesh covers the square`(seconds: Double) {
    let points = MeshDrift.points(at: seconds, isResting: false)
    for corner in [0, 2, 6, 8] {
      #expect(points[corner] == Self.grid[corner], "corner \(corner)")
    }
    #expect(points[1].y == 0, "the top edge's middle stays on the top edge")
    #expect(points[7].y == 1, "the bottom edge's middle stays on the bottom edge")
    #expect(points[3].x == 0, "the left edge's middle stays on the left edge")
    #expect(points[5].x == 1, "the right edge's middle stays on the right edge")
  }

  @Test
  func `the drift moves, and repeats every period`() {
    let start = MeshDrift.points(at: 0, isResting: false)
    let quarter = MeshDrift.points(at: 5, isResting: false)
    let period = MeshDrift.points(at: 20, isResting: false)
    #expect(start != quarter, "the gradient must drift")
    for (one, two) in zip(start, period) {
      #expect(abs(one.x - two.x) < 1e-5 && abs(one.y - two.y) < 1e-5)
    }
  }

  @Test
  func `over one period the centre swings the full amplitude each way`() {
    let xs = stride(from: 0.0, to: 20, by: 0.05).map { MeshDrift.points(at: $0, isResting: false)[4].x }
    let reach = Float(MeshDrift.amplitude) - 1e-3
    #expect(xs.contains { $0 >= 0.5 + reach })
    #expect(xs.contains { $0 <= 0.5 - reach })
  }

  @Test
  func `n stops fill the nine points by repeating in row-major order`() {
    let one = DeckTint(red: 1, green: 1, blue: 1)
    let two = DeckTint(red: 2, green: 2, blue: 2)
    let three = DeckTint(red: 3, green: 3, blue: 3)
    #expect(MeshDrift.colors([one]) == Array(repeating: one, count: 9), "one stop is a flat field")
    #expect(MeshDrift.colors([one, two]) == [one, two, one, two, one, two, one, two, one])
    #expect(MeshDrift.colors([one, two, three]) == [one, two, three, one, two, three, one, two, three])
    #expect(MeshDrift.colors([]).isEmpty, "no theme, no gradient")
  }

  // MARK: Private

  /// The even 3×3 grid, row by row.
  private static let grid: [SIMD2<Float>] = [0, 0.5, 1].flatMap { row in [0, 0.5, 1].map { SIMD2(Float($0), row) } }
}
