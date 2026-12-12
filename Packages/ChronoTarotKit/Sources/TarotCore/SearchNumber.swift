/// The number a folded numeral or query writes, from 0 to 39: in ASCII
/// digits, or as a Roman numeral in its standard form (IV, IX, XIX) or the
/// additive form a Tarot de Marseille prints (IIII, VIIII, XVIIII).
///
/// The parser is strict. A Roman numeral is up to three X followed by one of
/// I to IX, IIII or VIIII, so IIIII, VV, IIX, XL and XXXX write no number.
/// It reads folded text, whose letters are lower case.
struct SearchNumber: Hashable {
  // MARK: Lifecycle

  /// A number already read: `value`, written in digits if `isDigits`, or
  /// as a Roman numeral if not. It is not checked against ``highest``.
  init(value: Int, isDigits: Bool) {
    self.value = value
    self.isDigits = isDigits
  }

  /// The number `folded` writes, or `nil` if it writes anything else.
  init?(_ folded: String) {
    if let number = Self.digits(folded) {
      self.init(value: number, isDigits: true)
    } else if let number = Self.roman(folded) {
      self.init(value: number, isDigits: false)
    } else {
      return nil
    }
  }

  // MARK: Internal

  /// The highest number matched: Roman numerals are read up to XXXIX.
  static let highest = 39

  let value: Int

  /// Whether the number is written in digits rather than as a numeral.
  let isDigits: Bool

  // MARK: Private

  /// The value of each last part of a numeral, after its tens.
  private static let unitValues = [
    "": 0, "i": 1, "ii": 2, "iii": 3, "iiii": 4, "iv": 4, "v": 5,
    "vi": 6, "vii": 7, "viii": 8, "viiii": 9, "ix": 9,
  ]

  /// The value `folded` writes in digits, up to ``highest``.
  ///
  /// `Int()` accepts a leading "+" or "-", which a query for a card's
  /// number should not, so every character must be a number first. It
  /// needs no ASCII check of its own: `Int()` already rejects a number
  /// written in any other script, such as ٣, ३ or ³.
  private static func digits(_ folded: String) -> Int? {
    guard folded.allSatisfy(\.isNumber), let number = Int(folded), number <= highest else {
      return nil
    }

    return number
  }

  /// The value of a Roman numeral, standard or additive, up to ``highest``.
  private static func roman(_ folded: String) -> Int? {
    let tens = folded.prefix { $0 == "x" }.count
    guard tens <= 3, let units = unitValues[String(folded.dropFirst(tens))], tens + units > 0 else {
      return nil
    }

    return tens * 10 + units
  }
}
