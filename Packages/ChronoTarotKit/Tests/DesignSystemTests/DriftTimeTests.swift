import Testing
@testable import DesignSystem

/// The gradient freezes where it is when it pauses, and carries on from there
/// when it resumes, so nothing on screen depends on when a pause is reported
/// (UX-6, docs/SPEC.md 6.1, re: #152). Every time here is a number: the drift
/// reads no clock.
struct DriftTimeTests {
  // MARK: Internal

  @Test
  func `a drift that has never paused reads the time itself`() {
    let drift = DriftTime()
    #expect(drift.isRunning)
    #expect(!drift.awaitsFrame, "the first run is anchored at the reference date")
    #expect(drift.seconds(at: 7.3) == 7.3)
    #expect(drift.seconds(at: 0) == 0)
  }

  /// The points while paused are the points at the moment it paused, however
  /// long the pause lasts, and not the even grid it rests on.
  @Test(arguments: [0.0, 3.7, 12.5])
  func `paused, the mesh holds the points it showed as it paused`(pausedAt: Double) {
    var drift = DriftTime()
    let atPause = MeshDrift.points(of: drift, at: pausedAt, isResting: false)
    drift.pause(at: pausedAt)
    #expect(!drift.isRunning)
    for later in [pausedAt, pausedAt + 0.5, pausedAt + 30, pausedAt + 1000] {
      #expect(MeshDrift.points(of: drift, at: later, isResting: false) == atPause, "at \(later)")
    }
  }

  /// Resuming carries on from the frozen points with no jump: the first
  /// frame after it still shows them, and anchors the run, and from then on
  /// the drift moves on as far as the time does.
  @Test
  func `resumed, the mesh carries on from where it paused, with no jump`() {
    var drift = DriftTime()
    drift.pause(at: 12.5)
    let frozen = MeshDrift.points(of: drift, at: 12.5, isResting: false)
    #expect(!drift.awaitsFrame, "a paused drift waits for no frame")
    drift.resume()
    #expect(drift.isRunning)
    #expect(drift.awaitsFrame)
    #expect(MeshDrift.points(of: drift, at: 40, isResting: false) == frozen, "the first frame back is the frozen one")
    drift.noteFrame(at: 40)
    #expect(!drift.awaitsFrame)
    #expect(MeshDrift.points(of: drift, at: 40, isResting: false) == frozen, "anchoring the run moves nothing")
    #expect(drift.seconds(at: 41) == 13.5, "one second on, the drift is one second further")
    #expect(MeshDrift.points(of: drift, at: 41, isResting: false) == MeshDrift.points(at: 13.5, isResting: false))
  }

  @Test
  func `pauses add up: the drift runs only while it is running`() {
    var drift = DriftTime()
    drift.pause(at: 10)
    drift.resume()
    drift.noteFrame(at: 20)
    drift.pause(at: 25)
    #expect(drift.seconds(at: 90) == 15, "ten seconds, then five more")
    drift.resume()
    drift.noteFrame(at: 100)
    #expect(drift.seconds(at: 101) == 16)
  }

  /// A pause reported twice, a resume while running, or a frame after the
  /// run is anchored changes nothing, so a repeated report cannot move the
  /// mesh.
  @Test
  func `repeated reports change nothing`() {
    var drift = DriftTime()
    drift.pause(at: 10)
    drift.pause(at: 50)
    #expect(drift.seconds(at: 60) == 10, "the second pause does not move the held time")
    drift.resume()
    drift.noteFrame(at: 70)
    drift.resume()
    drift.noteFrame(at: 80)
    #expect(drift.seconds(at: 81) == 21, "the run stays anchored at its first frame")
  }

  @Test
  func `a frame while paused anchors nothing`() {
    var drift = DriftTime()
    drift.pause(at: 10)
    drift.noteFrame(at: 20)
    #expect(drift.seconds(at: 30) == 10)
    drift.resume()
    drift.noteFrame(at: 40)
    #expect(drift.seconds(at: 41) == 11)
  }

  /// Reduce Motion and Always On rest the mesh on its even grid, as before
  /// the drift could pause (UX-6, #30): what rests it is unchanged.
  @Test
  func `under Reduce Motion or in Always On the mesh rests on the grid, paused or not`() {
    var drift = DriftTime()
    #expect(MeshDrift.points(of: drift, at: 7.3, isResting: true) == Self.grid)
    drift.pause(at: 7.3)
    #expect(MeshDrift.points(of: drift, at: 9, isResting: true) == Self.grid)
    #expect(MeshDrift.rests(reduceMotion: true, isLuminanceReduced: false))
    #expect(MeshDrift.rests(reduceMotion: false, isLuminanceReduced: true))
    #expect(MeshDrift.rests(reduceMotion: true, isLuminanceReduced: true))
    #expect(!MeshDrift.rests(reduceMotion: false, isLuminanceReduced: false))
  }

  // MARK: Private

  /// The even 3×3 grid, row by row.
  private static let grid: [SIMD2<Float>] = [0, 0.5, 1].flatMap { row in [0, 0.5, 1].map { SIMD2(Float($0), row) } }
}
