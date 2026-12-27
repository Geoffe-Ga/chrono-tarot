/// How the wearer's note is cleaned before it is kept (FR-JRN-4,
/// docs/SPEC.md 8.6): at most ``limit`` characters, trimmed, with control
/// characters removed and runs of blank lines collapsed to one.
///
/// It works on Unicode scalars, because Swift reads "\r\n" as one
/// `Character`, and counts the limit in `Character`s, the grapheme clusters
/// the wearer sees, so an emoji joined by ZWJ is one character and is never
/// split. Cleaning is idempotent: a cleaned note cleans to itself.
public enum NoteSanitizer {
  // MARK: Public

  /// The most characters a note keeps (docs/SPEC.md 8.6).
  public static let limit = 500

  /// `text`, cleaned, in this order:
  ///
  /// 1. Each line ending becomes `\n`: CRLF, CR, NEL, LS, PS, VT and FF.
  /// 2. A tab becomes a space.
  /// 3. Every other control character (general category Cc), DEL and C1
  ///    included, is removed. Format characters (Cf), such as the joiner
  ///    emoji need, are kept.
  /// 4. A line of only white space is emptied, and a run of such lines
  ///    becomes one, using the same meaning of blank as the deck's text.
  /// 5. White space is trimmed from both ends.
  /// 6. The first ``limit`` characters are kept.
  /// 7. White space the cut left at the end is trimmed.
  public static func clean(_ text: String) -> String {
    let trimmed = trimmingWhiteSpace(collapsingBlankLines(lines(of: text)))
    return trimmingWhiteSpace(String(trimmed.prefix(limit)))
  }

  /// The note to keep for `text`: `text` cleaned, or `nil` when that leaves
  /// nothing, which is how saving an empty note deletes it.
  public static func note(from text: String) -> String? {
    let cleaned = clean(text)
    return cleaned.isEmpty ? nil : cleaned
  }

  /// Whether cleaning `text` cut it at ``limit``, so the wearer can be told
  /// the note was shortened.
  public static func wasShortened(_ text: String) -> Bool {
    trimmingWhiteSpace(collapsingBlankLines(lines(of: text))).count > limit
  }

  /// How many characters `text` leaves of ``limit`` once cleaned: never
  /// below zero.
  public static func remaining(after text: String) -> Int {
    limit - clean(text).count
  }

  // MARK: Private

  /// The scalars that end a line, besides LF itself and CR, which is read
  /// with the LF that may follow it.
  private static let lineEnds: Set<Unicode.Scalar> = ["\u{0085}", "\u{2028}", "\u{2029}", "\u{000B}", "\u{000C}"]

  /// `text`'s lines, with tabs made spaces and other control characters
  /// removed.
  private static func lines(of text: String) -> [String.UnicodeScalarView] {
    var lines: [String.UnicodeScalarView] = []
    var line = String.UnicodeScalarView()
    var afterCR = false
    for scalar in text.unicodeScalars {
      defer { afterCR = scalar == "\r" }
      if scalar == "\n", afterCR {
        continue
      }
      if scalar == "\n" || scalar == "\r" || lineEnds.contains(scalar) {
        lines.append(line)
        line = String.UnicodeScalarView()
      } else if scalar == "\t" {
        line.append(" ")
      } else if scalar.properties.generalCategory != .control {
        line.append(scalar)
      }
    }
    lines.append(line)
    return lines
  }

  /// `lines` joined by `\n`, with each blank line emptied and each run of
  /// blank lines made one.
  private static func collapsingBlankLines(_ lines: [String.UnicodeScalarView]) -> String {
    var kept: [String] = []
    for line in lines.map(String.init) {
      if line.isBlank {
        if kept.last?.isEmpty != true {
          kept.append("")
        }
      } else {
        kept.append(line)
      }
    }
    return kept.joined(separator: "\n")
  }

  /// `text` without the White_Space scalars at either end.
  private static func trimmingWhiteSpace(_ text: String) -> String {
    let scalars = text.unicodeScalars
    guard
      let first = scalars.firstIndex(where: { !$0.properties.isWhitespace }),
      let last = scalars.lastIndex(where: { !$0.properties.isWhitespace })
    else {
      return ""
    }

    return String(scalars[first ... last])
  }
}
