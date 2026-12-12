/// How far the gradient's drift has run, in seconds: a stopwatch that holds
/// its reading while the drift pauses and carries on from it when the drift
/// resumes, so the mesh freezes where it is rather than jumping (UX-6,
/// re: #152). A pause the gradient is told of, such as a change of page, the
/// Settings sheet, Always On, the wrist dropping with Always On off, or the
/// app going to the background, moves nothing when it is reported a frame
/// early or late (docs/SPEC.md 6.1). The last two reach it as the scene
/// leaving the active state (``MeshDrift/drifts(isAnimating:reduceMotion:isLuminanceReduced:scenePhase:)``,
/// re: #160), so on waking it carries on from where it froze, however long
/// the wrist was down.
///
/// It reads no clock. Every reading, pause and frame is given the time, the
/// gradient timeline's date in seconds, so a test drives it with numbers.
///
/// A resumed run is anchored at the first frame drawn after it, not at the
/// moment the resume is reported: until that frame the reading stays where
/// it paused, so a resume reported a little before or after the timeline
/// starts again moves nothing.
struct DriftTime: Equatable {
  // MARK: Lifecycle

  /// A drift that has run since the reference date, unpaused: its reading
  /// is the time itself.
  init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Internal

  /// Whether the drift is running: not paused.
  private(set) var isRunning = true

  /// Whether the drift has resumed and waits for its first frame to anchor
  /// the run.
  var awaitsFrame: Bool {
    isRunning && anchor == nil
  }

  /// The reading at `time`: the time held when it last paused, plus however
  /// long it has run since its run was anchored.
  func seconds(at time: Double) -> Double {
    guard isRunning, let anchor else {
      return held
    }

    return held + (time - anchor)
  }

  /// Whether the gradient drifts, as the view reports it at `time`, when it
  /// first shows and whenever it changes: a stop pauses the drift there, and
  /// a start resumes it.
  mutating func note(isDrifting: Bool, at time: Double) {
    if isDrifting {
      resume()
    } else {
      pause(at: time)
    }
  }

  /// Pauses the drift at `time`, holding the reading it shows then. A pause
  /// while paused changes nothing.
  mutating func pause(at time: Double) {
    guard isRunning else {
      return
    }

    held = seconds(at: time)
    anchor = nil
    isRunning = false
  }

  /// Resumes the drift from the reading it held. The run starts at the next
  /// frame, `noteFrame(at:)`; a resume while running changes nothing.
  mutating func resume() {
    isRunning = true
  }

  /// A frame drawn at `time`: the first one after a resume anchors the run
  /// there, so the reading carries on from where it paused.
  mutating func noteFrame(at time: Double) {
    if isRunning, anchor == nil {
      anchor = time
    }
  }

  // MARK: Private

  /// The reading when the current run began.
  private var held = 0.0

  /// The time the current run began, or `nil` while paused and until the
  /// first frame after a resume. The first run began at the reference date.
  private var anchor: Double? = 0
}
