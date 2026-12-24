import Foundation
import Testing
@testable import Journal

/// How the journal's containers are opened (#209).
///
/// The crash these guard against is a race inside Core Data that a test can
/// only make likely, never certain, so a test that tried to provoke it would
/// be a flaky one. What is pinned instead is the cause's absence: there is
/// one place that opens a container, and it lets one in at a time.
struct JournalContainerTests {
  // MARK: Internal

  /// A container made anywhere else, in a test included, would race the
  /// ones made through ``JournalContainer``.
  @Test
  func `every container in the package is opened by JournalContainer`() throws {
    let callers = try Self.swiftFiles().filter { file in
      try Self.code(of: file).contains { $0.contains(Self.call) }
    }
    #expect(callers.map(\.lastPathComponent) == ["JournalContainer.swift"])
  }

  @Test
  func `a container is opened while the lock is held`() throws {
    let source = Self.package.appending(path: "Sources/Journal/JournalContainer.swift")
    let code = try Self.code(of: source)
    let lock = try #require(code.firstIndex(of: "try opening.withLock { _ in"))
    let calls = code.indices.filter { code[$0].contains(Self.call) }
    #expect(calls == [lock + 1], "one call, the first thing done under the lock")
    #expect(code.contains("private static let opening = Mutex(())"), "one lock for the whole process")
  }

  // MARK: Private

  /// The call that opens a container, written in two parts so this file
  /// does not hold it.
  private static let call = "ModelContainer" + "("

  /// The package's directory, found from this file's path.
  private static let package = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent() // JournalTests
    .deletingLastPathComponent() // Tests
    .deletingLastPathComponent() // ChronoTarotKit

  /// Every Swift file of the package's sources and tests.
  private static func swiftFiles() throws -> [URL] {
    try ["Sources", "Tests"].flatMap { top in
      let root = package.appending(path: top)
      return try FileManager.default
        .subpathsOfDirectory(atPath: root.path(percentEncoded: false))
        .filter { $0.hasSuffix(".swift") }
        .map { root.appending(path: $0) }
    }
  }

  /// The lines of `file` that are not comments, each trimmed.
  private static func code(of file: URL) throws -> [String] {
    try String(contentsOf: file, encoding: .utf8)
      .split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.hasPrefix("//") }
  }
}
