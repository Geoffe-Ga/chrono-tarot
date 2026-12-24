#if DEBUG
import SwiftUI
import Testing
import TestSupport
@testable import DesignSystem

/// The Debug-only probe a UI test reads to learn the reveal style the draw
/// stage chose (QE-8, re: #188, #195). The stage lays it, from the Reduce
/// Motion the stage itself read, so the UI test proves the reveal saw the
/// launch's override, not only the root. Release compiles the whole file
/// out, and the archive guard's tests prove it.
@MainActor
struct ReduceMotionProbeTests {
  // MARK: Internal

  /// The probe names the reveal style, so the UI test checks the decision
  /// rather than the argument.
  @Test
  func `the probe names the reveal style the stage chose`() {
    #expect(ReduceMotionProbe.value(for: .crossFade) == "cross-fade")
    #expect(ReduceMotionProbe.value(for: .turnOver) == "turn over")
    #expect(ReduceMotionProbe.identifier == "debug.revealStyle")
  }

  /// Nothing shows the probe unless the launch hook asks for it, so a Debug
  /// build launched without the argument adds no element to the
  /// accessibility tree.
  @Test
  func `the probe is off until the launch turns it on`() {
    #expect(!EnvironmentValues().showsReduceMotionProbe)
  }

  /// The probe draws nothing and `ImageRenderer` has no accessibility tree,
  /// so the stage's source is pinned: its last modifier is the probing, in
  /// Debug only, fed the Reduce Motion the stage read for its own morph.
  @Test
  func `the draw stage lays the probe from the Reduce Motion it reads, in Debug only`() throws {
    let lines = try Self.lines(of: "Glass/DrawStage.swift")
    let probing = try #require(lines.firstIndex(of: ".modifier(ReduceMotionProbing(reduceMotion: reduceMotion))"))
    #expect(lines[probing - 1] == "#if DEBUG", "the probing is compiled only in Debug")
    #expect(lines[probing + 1] == "#endif")
    #expect(lines.contains("let style = MorphStyle(reduceMotion: reduceMotion)"), "the morph reads the same value")
    #expect(lines.contains("@Environment(\\.accessibilityReduceMotion) private var reduceMotion"))
    #expect(lines.count { $0.contains("ReduceMotionProbing(") } == 1, "the stage lays one probe")
  }

  /// The probing lays one probe, only when the launch asked for it, and
  /// names the style of the Reduce Motion it was handed.
  @Test
  func `the probing lays one probe, only when asked, for the stage's Reduce Motion`() throws {
    let lines = try Self.lines(of: "Glass/ReduceMotionProbing.swift")
    let code = lines.filter { !$0.hasPrefix("//") }
    let body = try #require(Repository.block(startingWith: "func body(content: Content)", in: code))
    #expect(body.count { $0.contains("ReduceMotionProbe(") } == 1, "the probing lays one probe")
    let condition = try #require(body.firstIndex(of: "if showsProbe {"))
    #expect(body[condition + 1] == "ReduceMotionProbe(style: RevealStyle(reduceMotion: reduceMotion))")
    #expect(code.contains("@Environment(\\.showsReduceMotionProbe) private var showsProbe"))
    #expect(code.first == "#if DEBUG" && code.last == "#endif", "the whole file is compiled only in Debug")
  }

  // MARK: Private

  /// The trimmed lines of `file` under DesignSystem's sources, empty lines
  /// left out.
  private static func lines(of file: String) throws -> [String] {
    try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/\(file)").filter { !$0.isEmpty }
  }
}
#endif
