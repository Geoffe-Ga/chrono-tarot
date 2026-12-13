import Testing
@testable import TestSupport

/// The source lines a test pins wiring by: whole lines, trimmed, however the
/// file ends its lines.
struct RepositoryTests {
  @Test(arguments: ["\n", "\r\n", "\r"])
  func `a source splits into trimmed lines whatever its line endings`(ending: String) {
    let source = ["struct A {", "  let a = 1", "", "\t.sensoryFeedback(x) ", "}"].joined(separator: ending)
    let lines = Repository.lines(of: source)
    #expect(lines == ["struct A {", "let a = 1", "", ".sensoryFeedback(x)", "}"])
    #expect(lines.count { $0.contains(".sensoryFeedback(") } == 1)
  }

  @Test
  func `a pinned source file reads as its lines`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/TestSupport/Repository.swift")
    #expect(lines.first == "public import Foundation")
    #expect(lines.contains("public enum Repository {"))
  }
}
