import Testing
@testable import TarotCore

/// How a note is cleaned before it is kept (FR-JRN-4, docs/SPEC.md 8.6).
///
/// Serialized, so only one test at a time runs the sanitizer. Coverage
/// counters are not atomic, and llvm-cov works some line counts out by
/// subtracting one counter from another, so sixty parameterized cases racing
/// through the same loop could lose an increment and report a line that ran
/// as never run: TarotCore read 99.74% on Linux on one run (CI job
/// 151052473789) and 100% on the run before, on the same code.
@Suite(.serialized)
struct NoteSanitizerTests {
  /// One input and what cleaning makes of it.
  struct Case: CustomTestStringConvertible {
    let name: String
    let raw: String
    let clean: String

    var testDescription: String {
      name
    }
  }

  /// Every rule, one row each. Idempotence is checked over all of them.
  static let cases: [Case] = [
    Case(name: "the issue's example", raw: "  hi\u{0007}\n\n\n\nthere  ", clean: "hi\n\nthere"),
    Case(name: "leading and trailing white space", raw: "\u{3000} \n\u{00A0}hello\u{2003}\n ", clean: "hello"),
    Case(name: "C0 controls", raw: "a\u{0000}b\u{0001}c\u{001F}d", clean: "abcd"),
    Case(name: "DEL", raw: "a\u{007F}b", clean: "ab"),
    Case(name: "C1 controls", raw: "a\u{0080}b\u{009F}c", clean: "abc"),
    Case(name: "a tab becomes a space", raw: "a\tb", clean: "a b"),
    Case(name: "CRLF", raw: "a\r\nb", clean: "a\nb"),
    Case(name: "CR", raw: "a\rb", clean: "a\nb"),
    Case(name: "NEL", raw: "a\u{0085}b", clean: "a\nb"),
    Case(name: "LS", raw: "a\u{2028}b", clean: "a\nb"),
    Case(name: "PS", raw: "a\u{2029}b", clean: "a\nb"),
    Case(name: "VT and FF", raw: "a\u{000B}b\u{000C}c", clean: "a\nb\nc"),
    Case(name: "two blank lines", raw: "a\n\n\nb", clean: "a\n\nb"),
    Case(name: "three blank lines", raw: "a\n\n\n\nb", clean: "a\n\nb"),
    Case(name: "ten blank lines", raw: "a" + String(repeating: "\n", count: 11) + "b", clean: "a\n\nb"),
    Case(name: "white space only lines", raw: "a\n  \n\t\n \u{3000}\nb", clean: "a\n\nb"),
    Case(name: "one blank line is kept", raw: "a\n\nb", clean: "a\n\nb"),
    Case(name: "a blank line is emptied", raw: "a\n   \nb", clean: "a\n\nb"),
    Case(name: "a control on an otherwise blank line", raw: "a\n\u{0007}\n\n\nb", clean: "a\n\nb"),
    Case(name: "CRLF blank lines", raw: "a\r\n\r\n\r\n\r\nb", clean: "a\n\nb"),
    Case(name: "combining marks", raw: "cafe\u{0301} n\u{0303}", clean: "cafe\u{0301} n\u{0303}"),
    Case(name: "CJK", raw: "塔羅牌の記録", clean: "塔羅牌の記録"),
    Case(name: "right to left", raw: "קלף היום", clean: "קלף היום"),
    Case(
      name: "ZWJ and other format characters",
      raw: "a\u{200D}b\u{200E}c\u{FEFF}d",
      clean: "a\u{200D}b\u{200E}c\u{FEFF}d",
    ),
    Case(name: "empty", raw: "", clean: ""),
    Case(name: "white space only", raw: " \n\t\r\n\u{3000} ", clean: ""),
    Case(name: "controls only", raw: "\u{0007}\u{0000}", clean: ""),
  ]

  @Test
  func `cleaning trims the ends, removes control characters, and collapses blank lines`() {
    #expect(NoteSanitizer.clean("  hi\u{0007}\n\n\n\nthere  ") == "hi\n\nthere")
  }

  @Test(arguments: cases)
  func `each rule cleans as written`(row: Case) {
    #expect(NoteSanitizer.clean(row.raw) == row.clean)
  }

  @Test(arguments: cases)
  func `cleaning twice is the same as cleaning once`(row: Case) {
    let once = NoteSanitizer.clean(row.raw)
    #expect(NoteSanitizer.clean(once) == once)
  }

  @Test(arguments: [500, 501, 5000])
  func `a note keeps at most its first 500 characters`(length: Int) {
    let raw = String(repeating: "a", count: length)
    let cleaned = NoteSanitizer.clean(raw)
    #expect(cleaned.count == min(length, NoteSanitizer.limit))
    #expect(NoteSanitizer.wasShortened(raw) == (length > NoteSanitizer.limit))
    #expect(NoteSanitizer.clean(cleaned) == cleaned)
  }

  /// A family emoji is one character of several scalars joined by ZWJ, so
  /// it counts once and is never split at the limit.
  @Test
  func `an emoji at the limit counts as one character and is never split`() {
    let family = "👨‍👩‍👧‍👦"
    let fits = String(repeating: "a", count: 499) + family
    #expect(NoteSanitizer.clean(fits) == fits)
    #expect(NoteSanitizer.clean(fits).count == 500)
    let over = String(repeating: "a", count: 500) + family
    #expect(NoteSanitizer.clean(over) == String(repeating: "a", count: 500))
  }

  /// Cutting at the limit can leave white space at the end, which is trimmed
  /// again, so the kept note never ends in a space.
  @Test
  func `white space left at the cut is trimmed`() {
    let raw = String(repeating: "a", count: 499) + "  tail"
    #expect(NoteSanitizer.clean(raw) == String(repeating: "a", count: 499))
  }

  @Test
  func `a note that cleans to nothing is no note`() {
    #expect(NoteSanitizer.note(from: "") == nil)
    #expect(NoteSanitizer.note(from: " \n\t ") == nil)
    #expect(NoteSanitizer.note(from: "\u{0007}") == nil)
    #expect(NoteSanitizer.note(from: "  hi  ") == "hi")
  }

  @Test
  func `a note within the limit was not shortened`() {
    #expect(!NoteSanitizer.wasShortened(""))
    #expect(!NoteSanitizer.wasShortened("  " + String(repeating: "a", count: 500) + "  "))
  }

  @Test
  func `the characters left count graphemes after cleaning`() {
    #expect(NoteSanitizer.remaining(after: "") == 500)
    #expect(NoteSanitizer.remaining(after: "  ab  ") == 498)
    #expect(NoteSanitizer.remaining(after: "👨‍👩‍👧‍👦") == 499)
    #expect(NoteSanitizer.remaining(after: String(repeating: "a", count: 600)) == 0)
  }
}
