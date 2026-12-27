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

  /// A block runs from the line that opens it to the line that closes the
  /// brace it opens, however its signature wraps, with the braces of nested
  /// blocks and of comments left out of the count.
  @Test
  func `a block runs from its opening line to the brace that closes it`() throws {
    let lines = Repository.lines(of: """
    struct A {
      func first(
        a: Int,
      ) -> Int {
        // a comment's { brace is not code
        if a > 0 { return a }
        return 0
      }

      func second() {}
    }
    """)
    let first = try #require(Repository.block(startingWith: "func first(", in: lines))
    #expect(Array(first) == Array(lines[1 ... 7]))
    let second = try #require(Repository.block(startingWith: "func second(", in: lines))
    #expect(Array(second) == ["func second() {}"])
    #expect(Repository.block(startingWith: "func third(", in: lines) == nil, "no such block")
    #expect(Repository.block(startingWith: "func first(", in: Array(lines[0 ... 5])) == nil, "a block never closed")
  }
}
