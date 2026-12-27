import Foundation
import Testing
import TestSupport

/// Reads the package's tests and their doubles, so that a wait that ignores
/// cancellation, and hangs the run instead of failing, cannot come back
/// (#228).
struct WaitingRuleTests {
  // MARK: Internal

  /// `Task.yield()` is what a loop of one's own polls with.
  @Test(arguments: [
    (["Task", "yield("].joined(separator: "."), "WaitUntil.swift"),
    (["withChecked", "Continuation"].joined(), "Gate.swift"),
    (["withUnsafe", "Continuation"].joined(), "Gate.swift"),
    (["withChecked", "ThrowingContinuation"].joined(), "Gate.swift"),
    (["withUnsafe", "ThrowingContinuation"].joined(), "Gate.swift"),
  ])
  func `only the shared helpers wait by themselves`(primitive: String, home: String) throws {
    let offenders = try Self.sources()
      .filter { source in
        source.name != home && source.code.contains { $0.contains(primitive) }
      }
      .map(\.name)
    #expect(offenders.isEmpty, "wait with waitUntil, Gate or Call instead of \(primitive)")
  }

  @Test
  func `every suite that waits has a time limit`() throws {
    let suites = try Self.sources().filter { $0.code.contains { $0.hasPrefix("@Test") } }
    let waiting = suites.filter { $0.code.contains(where: Self.waits) }
    #expect(waiting.count > 20, "the rule finds the suites that wait")
    let unlimited = waiting.filter { !$0.code.contains { $0.hasPrefix("@Suite(.timeLimit(") } }.map(\.name)
    #expect(unlimited.isEmpty, "add @Suite(.timeLimit(.minutes(1)))")
  }

  // MARK: Private

  /// A Swift file, and its lines that are not comments.
  private struct Source {
    let name: String
    let code: [String]
  }

  /// Whether `line` waits, makes a call to wait for, or has a double hold.
  /// A stub's `hold(entries)` only sets what it contains, so `hold` counts as
  /// a wait only as ``Gate`` spells it.
  private static func waits(_ line: String) -> Bool {
    line.contains(/\b(waitUntil\(|Call ?[({])/)
      || line.contains(/\.(hold\((\)|pastCancellation)|(holdSaves|holdNext\w*|untilHolding)\()/)
  }

  /// Every Swift file of the package's tests and of TestSupport.
  private static func sources() throws -> [Source] {
    let package = "Packages/ChronoTarotKit"
    let files = try ["Tests", "Sources/TestSupport"].flatMap { directory in
      let path = "\(package)/\(directory)"
      return try FileManager.default
        .subpathsOfDirectory(atPath: Repository.root.appending(path: path).path)
        .filter { $0.hasSuffix(".swift") }
        .map { "\(path)/\($0)" }
    }
    try #require(files.count > 100, "the sources are where they are looked for")
    return try files.map { file in
      let lines = try Repository.sourceLines(file)
      return Source(name: String(file.split(separator: "/").last ?? ""), code: lines.filter { !$0.hasPrefix("//") })
    }
  }
}
