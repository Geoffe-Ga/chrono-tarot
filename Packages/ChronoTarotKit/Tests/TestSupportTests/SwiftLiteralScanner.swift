import Foundation

/// Finds the string literals in Swift source, and the call each is in. It
/// reads the text as the compiler's lexer would, as far as this package's
/// SwiftFormat style needs: raw strings and block comments are not known.
struct SwiftLiteralScanner {
  // MARK: Lifecycle

  private init(_ code: String) {
    self.code = Array(code.utf8)
  }

  // MARK: Internal

  /// The literals a Release build of `source` holds: none in a comment, in
  /// an `#if DEBUG` branch or in a `#Preview`.
  static func shippedLiterals(in source: String) -> [SwiftLiteral] {
    var scanner = Self(shipped(source))
    return scanner.scan()
  }

  // MARK: Private

  /// An open bracket: the call it opens, if it is a call's, and the label of
  /// the argument being read.
  private struct Bracket {
    let isParenthesis: Bool
    let call: String?
    var label: String?
  }

  private static let quote = UInt8(ascii: "\"")
  private static let backslash = UInt8(ascii: "\\")
  private static let tripleQuote = [quote, quote, quote]

  private let code: [UInt8]
  private var index = 0
  private var open: [Bracket] = []
  private var found: [SwiftLiteral] = []

  /// `source` without the lines a Release build leaves out.
  private static func shipped(_ source: String) -> String {
    var branches: [Bool] = []
    var isPreview = false
    var kept: [Substring] = []
    for line in source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
      let trimmed = line.trimmingCharacters(in: .whitespaces)
      if trimmed.hasPrefix("#if") {
        branches.append(!trimmed.hasPrefix("#if DEBUG"))
      } else if trimmed.hasPrefix("#else") {
        // Every other branch may ship, whatever the condition.
        branches[branches.count - 1] = true
      } else if trimmed.hasPrefix("#endif") {
        branches.removeLast()
      } else if line.hasPrefix("#Preview") {
        isPreview = true
      } else if isPreview {
        isPreview = line != "}"
      } else if branches.allSatisfy(\.self) {
        kept.append(line)
      }
    }
    return kept.joined(separator: "\n")
  }

  private static func isWord(_ byte: UInt8) -> Bool {
    let scalar = Unicode.Scalar(byte)
    return byte < 0x80 && (scalar.properties.isAlphabetic || (0x30 ... 0x39).contains(byte) || byte == 0x5F)
  }

  private static func isSpace(_ byte: UInt8) -> Bool {
    byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\n")
  }

  private mutating func scan() -> [SwiftLiteral] {
    while index < code.count {
      step()
    }
    return found
  }

  /// Reads one token of code.
  private mutating func step() {
    switch code[index] {
    case Self.quote:
      let text = literal()
      let bracket = open.last { $0.isParenthesis }
      found.append(SwiftLiteral(text: text, call: bracket?.call, label: bracket?.label))
      return

    case UInt8(ascii: "/") where starts(with: Array("//".utf8)):
      index = code[index...].firstIndex(of: UInt8(ascii: "\n")) ?? code.count
      return

    case UInt8(ascii: "("):
      open.append(Bracket(isParenthesis: true, call: word(before: index).text))

    case UInt8(ascii: "["):
      open.append(Bracket(isParenthesis: false, call: nil))

    case UInt8(ascii: "{"):
      // A closure is no argument to show, whatever call it is handed to.
      open.append(Bracket(isParenthesis: true, call: nil))

    case UInt8(ascii: ")"),
         UInt8(ascii: "]"),
         UInt8(ascii: "}"):
      _ = open.popLast()

    default:
      readLabel()
    }
    index += 1
  }

  /// Takes a comma as the end of an argument, and a word between the start
  /// of one and a colon as its label, unlike a ternary's.
  private mutating func readLabel() {
    guard let bracket = open.last, bracket.isParenthesis else {
      return
    }

    if code[index] == UInt8(ascii: ",") {
      open[open.count - 1].label = nil
    } else if code[index] == UInt8(ascii: ":") {
      let label = word(before: index)
      let before = code[..<label.start].last { !Self.isSpace($0) }
      if before == UInt8(ascii: "(") || before == UInt8(ascii: ",") {
        open[open.count - 1].label = label.text
      }
    }
  }

  /// The word that ends just before `end`, `nil` if there is none, and where
  /// it starts.
  private func word(before end: Int) -> (text: String?, start: Int) {
    var start = end
    while start > 0, Self.isWord(code[start - 1]) {
      start -= 1
    }
    return (start == end ? nil : String(bytes: code[start ..< end], encoding: .utf8), start)
  }

  /// Reads the literal at `index`, to just past its closing quote.
  private mutating func literal() -> String {
    let delimiter = starts(with: Self.tripleQuote) ? Self.tripleQuote : [Self.quote]
    var text: [UInt8] = []
    index += delimiter.count
    while index < code.count, !starts(with: delimiter) {
      if code[index] != Self.backslash {
        text.append(code[index])
        index += 1
      } else if starts(with: Array("\\(".utf8)) {
        index += 2
        skipInterpolation()
      } else {
        // An escape stands for a mark or a line's end, never for a letter.
        text.append(UInt8(ascii: " "))
        index += 2
      }
    }
    index += delimiter.count
    // Cut only at ASCII quotes and escapes, so it is always whole UTF-8.
    return String(bytes: text, encoding: .utf8) ?? "unreadable text"
  }

  /// Passes over an interpolation, to just past its closing bracket, and the
  /// literals in it.
  private mutating func skipInterpolation() {
    var depth = 1
    while index < code.count, depth > 0 {
      switch code[index] {
      case Self.quote:
        _ = literal()
        continue

      case UInt8(ascii: "("):
        depth += 1

      case UInt8(ascii: ")"):
        depth -= 1

      default:
        break
      }
      index += 1
    }
  }

  private func starts(with bytes: [UInt8]) -> Bool {
    code[index...].starts(with: bytes)
  }
}
