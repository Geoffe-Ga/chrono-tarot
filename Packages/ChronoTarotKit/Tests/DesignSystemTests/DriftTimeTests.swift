import SwiftUI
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

  /// Reduce Motion, which stops ambient motion, rests the mesh on its even
  /// grid, paused or not.
  @Test
  func `under Reduce Motion the mesh rests on the grid, paused or not`() {
    var drift = DriftTime()
    #expect(MeshDrift.rests(reduceMotion: true))
    #expect(!MeshDrift.rests(reduceMotion: false))
    #expect(!MeshDrift.drifts(isAnimating: true, reduceMotion: true, isLuminanceReduced: false, scenePhase: .active))
    #expect(MeshDrift.points(of: drift, at: 7.3, isResting: true) == Self.grid)
    drift.pause(at: 7.3)
    #expect(MeshDrift.points(of: drift, at: 9, isResting: true) == Self.grid)
  }

  /// In Always On the gradient freezes where it is, as UX-6 says: it stops
  /// drifting, does not rest on the grid, and holds the points it showed as
  /// the screen dimmed. When the screen brightens it carries on from there
  /// (#30, re: #152).
  @Test
  func `in Always On the mesh freezes where it is, and carries on when the screen brightens`() {
    var drift = DriftTime()
    let dimmed = MeshDrift.drifts(isAnimating: true, reduceMotion: false, isLuminanceReduced: true, scenePhase: .active)
    #expect(!dimmed, "nothing drifts while the screen is dimmed")
    let isResting = MeshDrift.rests(reduceMotion: false)
    let atDim = MeshDrift.points(of: drift, at: 12.5, isResting: isResting)
    #expect(atDim != Self.grid, "the mesh was drifting, off the grid")
    drift.note(isDrifting: dimmed, at: 12.5)
    #expect(MeshDrift.points(of: drift, at: 60, isResting: isResting) == atDim, "frozen, not rested")
    let lit = MeshDrift.drifts(isAnimating: true, reduceMotion: false, isLuminanceReduced: false, scenePhase: .active)
    #expect(lit)
    drift.note(isDrifting: lit, at: 90)
    drift.noteFrame(at: 90)
    #expect(MeshDrift.points(of: drift, at: 90, isResting: isResting) == atDim, "no jump as it brightens")
  }

  /// The gradient drifts only while its caller animates it, Reduce Motion
  /// is off, the screen is lit and the app is active: not in the
  /// background, nor while the wrist is down with Always On off (re: #160).
  @Test(arguments: [
    (true, false, false, ScenePhase.active, true),
    (false, false, false, ScenePhase.active, false),
    (true, true, false, ScenePhase.active, false),
    (true, false, true, ScenePhase.active, false),
    (true, false, false, ScenePhase.inactive, false),
    (true, false, false, ScenePhase.background, false),
  ])
  func `the gradient drifts only while animated, with Reduce Motion off, the screen lit and the app active`(
    isAnimating: Bool,
    reduceMotion: Bool,
    isLuminanceReduced: Bool,
    scenePhase: ScenePhase,
    drifts: Bool,
  ) {
    let decided = MeshDrift.drifts(
      isAnimating: isAnimating,
      reduceMotion: reduceMotion,
      isLuminanceReduced: isLuminanceReduced,
      scenePhase: scenePhase,
    )
    #expect(decided == drifts)
  }

  /// With Always On off, the wrist dropping makes the app inactive, and in
  /// time sends it to the background, while the timeline's date moves on.
  /// The drift pauses as the app leaves the active state, so raising the
  /// wrist shows the mesh where it was left, and it carries on from there
  /// with no jump (re: #160).
  @Test(arguments: [ScenePhase.inactive, .background])
  func `with the wrist down the mesh freezes where it is, and carries on with no jump when raised`(
    away: ScenePhase,
  ) {
    var drift = DriftTime()
    let isResting = MeshDrift.rests(reduceMotion: false)
    let atDrop = MeshDrift.points(of: drift, at: 12.5, isResting: isResting)
    let down = MeshDrift.drifts(isAnimating: true, reduceMotion: false, isLuminanceReduced: false, scenePhase: away)
    drift.note(isDrifting: down, at: 12.5)
    #expect(!drift.isRunning, "the drift pauses as the app leaves the active state")
    #expect(MeshDrift.points(of: drift, at: 72.5, isResting: isResting) == atDrop, "a minute later it has not moved")
    let raised = MeshDrift.drifts(
      isAnimating: true,
      reduceMotion: false,
      isLuminanceReduced: false,
      scenePhase: .active,
    )
    drift.note(isDrifting: raised, at: 72.5)
    #expect(drift.isRunning)
    drift.noteFrame(at: 72.5)
    #expect(
      MeshDrift.points(of: drift, at: 72.5, isResting: isResting) == atDrop,
      "the first frame back is the frozen one",
    )
    #expect(drift.seconds(at: 73.5) == 13.5, "one second after the wrist is raised, one second further")
  }

  /// The app's state changes neither of the other stills: in Always On the
  /// mesh freezes rather than rests, and under Reduce Motion it rests on
  /// the grid, whether the app is active or not (re: #160).
  @Test(arguments: [ScenePhase.active, .inactive, .background])
  func `the app's state changes neither Always On's freeze nor Reduce Motion's rest`(scenePhase: ScenePhase) {
    #expect(!MeshDrift.drifts(isAnimating: true, reduceMotion: false, isLuminanceReduced: true, scenePhase: scenePhase))
    #expect(!MeshDrift.drifts(isAnimating: true, reduceMotion: true, isLuminanceReduced: false, scenePhase: scenePhase))
  }

  /// The view only forwards whether the gradient drifts: a stop pauses the
  /// drift where it is, and a start resumes it.
  @Test
  func `a stop pauses the drift where it is, and a start resumes it`() {
    var drift = DriftTime()
    drift.note(isDrifting: false, at: 12.5)
    #expect(!drift.isRunning)
    #expect(drift.seconds(at: 40) == 12.5)
    drift.note(isDrifting: true, at: 40)
    #expect(drift.isRunning)
    #expect(drift.awaitsFrame)
    drift.noteFrame(at: 40)
    #expect(drift.seconds(at: 41) == 13.5)
  }

  /// A gradient first shown paused, as behind the Settings sheet or in
  /// Always On, holds where it first drew, and resuming carries on from
  /// there: the view reports the first state too (`initial: true`).
  @Test
  func `a gradient first shown paused holds where it first drew, and resumes from there`() {
    var drift = DriftTime()
    drift.note(isDrifting: false, at: 500)
    #expect(drift.seconds(at: 900) == 500)
    drift.note(isDrifting: true, at: 900)
    drift.noteFrame(at: 900)
    #expect(drift.seconds(at: 901) == 501)
  }

  // MARK: Private

  /// The even 3×3 grid, row by row.
  private static let grid: [SIMD2<Float>] = [0, 0.5, 1].flatMap { row in [0, 0.5, 1].map { SIMD2(Float($0), row) } }
}
