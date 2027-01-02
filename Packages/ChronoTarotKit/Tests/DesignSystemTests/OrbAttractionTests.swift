import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// How the draw orb draws the eye at rest (docs/SPEC.md 6.3, #281): a pure
/// function of the time, so every moment here is a number.
@MainActor
struct OrbAttractionTests {
  // MARK: Internal

  @Test
  func `a glimmer crosses the orb every 4 seconds, and every second one ends in a burst`() {
    #expect(Motion.glimmerPeriod == .seconds(4))
    #expect(Motion.glimmerRest == .seconds(1))
    #expect(Motion.glimmer == .milliseconds(1400))
    #expect(Motion.burstPeriod == .seconds(8))
    #expect(Motion.burst == .milliseconds(900))
  }

  @Test(arguments: [
    (0.0, Double?.none, Double?.none),
    (0.99, nil, nil),
    (1.0, 0.0, nil),
    (1.7, 0.5, nil),
    (2.85, nil, 0.5),
    (3.5, nil, nil),
    (5.7, 0.5, nil),
    (6.85, nil, nil),
    (9.7, 0.5, nil),
    (10.85, nil, 0.5),
  ])
  func `the orb rests, glimmers, and bursts after every second glimmer`(
    seconds: Double,
    glimmer: Double?,
    burst: Double?,
  ) {
    let orb = OrbAttraction(at: seconds)
    #expect((orb.glimmer == nil) == (glimmer == nil) && abs((orb.glimmer ?? 0) - (glimmer ?? 0)) < 1e-9)
    #expect((orb.burst == nil) == (burst == nil) && abs((orb.burst ?? 0) - (burst ?? 0)) < 1e-9)
  }

  /// It plays only where the gradient drifts: a caller that wants it, Reduce
  /// Motion off, the screen lit and the app active (UX-2, UX-6).
  @Test(arguments: [
    (true, false, false, ScenePhase.active, true),
    (false, false, false, ScenePhase.active, false),
    (true, true, false, ScenePhase.active, false),
    (true, false, true, ScenePhase.active, false),
    (true, false, false, ScenePhase.inactive, false),
    (true, false, false, ScenePhase.background, false),
  ])
  func `it plays only while wanted, with Reduce Motion off, the screen lit and the app active`(
    isWanted: Bool,
    reduceMotion: Bool,
    isLuminanceReduced: Bool,
    scenePhase: ScenePhase,
    plays: Bool,
  ) {
    let decided = OrbAttraction.plays(
      isWanted: isWanted,
      reduceMotion: reduceMotion,
      isLuminanceReduced: isLuminanceReduced,
      scenePhase: scenePhase,
    )
    #expect(decided == plays)
  }

  /// The band starts and ends wholly off the orb, so nothing pops in.
  @Test
  func `the glimmer enters from the orb's left edge and leaves by its right`() {
    let first = OrbGlimmer.band(at: 0)
    let last = OrbGlimmer.band(at: 1)
    #expect(hypot(first.end.x - 0.5, first.end.y - 0.5) >= 0.499 && first.end.x < 0.5)
    #expect(hypot(last.start.x - 0.5, last.start.y - 0.5) >= 0.499 && last.start.x > 0.5)
  }

  /// At every moment each spark, points and all, lies in the burst's room,
  /// which its canvas clips to as well.
  @Test(arguments: [0.0, 0.25, 0.5, 0.75, 0.999])
  func `every spark keeps to the burst's room, hardly above or below the orb`(progress: Double) {
    let sparks = OrbSpark.burst(at: progress)
    #expect(sparks.count == OrbSpark.count)
    for spark in sparks {
      #expect(abs(spark.place.x) + spark.radius <= OrbSpark.width + 1e-9)
      #expect(abs(spark.place.y) + spark.radius <= OrbSpark.height + 1e-9)
      #expect((0 ... 1).contains(spark.opacity))
    }
    #expect(OrbSpark.burst(at: progress) == sparks, "every burst is the same (RNG-1)")
  }

  @Test
  func `sparks start behind the orb, fly out and fade`() throws {
    let start = try #require(OrbSpark.burst(at: 0).first)
    let end = try #require(OrbSpark.burst(at: 0.999).first)
    #expect(hypot(start.place.x, start.place.y) + start.radius < 1, "hidden by the orb")
    #expect(hypot(end.place.x, end.place.y) > 1.2)
    #expect(start.opacity == 1 && end.opacity < 0.01)
  }

  /// Each part is drawn as the decisions say: the view adds no timeline of
  /// its own, and while the orb is at rest there is none to draw frames.
  @Test
  func `the timeline exists only while the attraction plays, and draws nothing else`() throws {
    let timeline = try Self.lines(of: "AttractionTimeline.swift")
    let body = try #require(Repository.block(startingWith: "var body", in: timeline))
    #expect(body.first { $0.hasPrefix("if ") } == "if OrbAttraction.plays(")
    #expect(body.contains("AttractionRun(content: content)"))
    #expect(body.contains(".allowsHitTesting(false)") && body.contains(".accessibilityHidden(true)"))
    let run = try Self.lines(of: "AttractionRun.swift")
    #expect(run.contains("TimelineView(.animation(minimumInterval: Motion.attractionFrameInterval)) { context in"))
    #expect(Motion.attractionFrameInterval == Motion.gradientFrameInterval)
    let style = try Self.lines(of: "OrbButtonStyle.swift")
    #expect(style.contains("AttractionTimeline(isWanted: attracts) { OrbGlimmer(progress: $0.glimmer) }"))
    #expect(style
      .contains("AttractionTimeline(isWanted: attracts) { OrbSparks(diameter: diameter, progress: $0.burst) }"))
  }

  @Test
  func `a burst is drawn in its room, and nothing is between two`() throws {
    let drawn = try #require(Rendered.drawnBox(
      of: OrbSparks(diameter: 100, progress: 0.5),
      width: 150,
      height: 112,
    ))
    #expect(drawn.width > 110 && drawn.width <= 150)
    #expect(drawn.height > 90 && drawn.height <= 112)
    let glimmer = try #require(Rendered.drawnBox(
      of: OrbGlimmer(progress: 0.5).frame(width: 100, height: 100),
      width: 100,
      height: 100,
    ))
    #expect(glimmer.width < 90 && glimmer.height > 90, "a band, clipped to the orb: \(glimmer)")
  }

  // MARK: Private

  /// The trimmed lines of a source file of the orb's.
  private static func lines(of file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/Glass/\(file)")
  }
}
