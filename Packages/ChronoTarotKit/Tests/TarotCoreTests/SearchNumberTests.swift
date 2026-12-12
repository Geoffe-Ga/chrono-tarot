import Testing
@testable import TarotCore

/// The number a folded numeral or query writes: digits, or a Roman numeral
/// in its standard or additive form, from 0 to 39 (re: #164).
struct SearchNumberTests {
  @Test(arguments: [
    ("i", 1), ("ii", 2), ("iii", 3), ("iiii", 4), ("iv", 4), ("v", 5), ("vi", 6), ("vii", 7), ("viii", 8),
    ("viiii", 9), ("ix", 9), ("x", 10), ("xiiii", 14), ("xiv", 14), ("xix", 19), ("xviiii", 19), ("xx", 20),
    ("xxi", 21), ("xxxix", 39), ("xxxviiii", 39),
  ])
  func `a Roman numeral has its value, in the standard or the additive form`(numeral: String, value: Int) {
    #expect(SearchNumber(numeral) == SearchNumber(value: value, isDigits: false))
  }

  @Test(arguments: [("0", 0), ("4", 4), ("04", 4), ("19", 19), ("39", 39)])
  func `digits have their value up to 39`(digits: String, value: Int) {
    #expect(SearchNumber(digits) == SearchNumber(value: value, isDigits: true))
  }

  @Test(arguments: [
    "", "iiiii", "viiiii", "vv", "iix", "iiv", "ivi", "ixi", "vx", "xxxx", "xxxxi", "xl", "l", "c", "m", "xm",
    "IV", "x i", "40", "99", "+3", "-3", "3 ", "99999999999999999999999", "\u{663}", "\u{969}", "\u{B3}",
    "\u{2163}",
  ])
  func `anything else writes no number`(text: String) {
    #expect(SearchNumber(text) == nil)
  }

  @Test(arguments: 1 ... 39)
  func `every standard numeral the deck defaults to reads back as its value`(number: Int) {
    let folded = CardSearch.fold(StandardOrder.roman(number))
    #expect(SearchNumber(folded)?.value == number)
  }

  /// Reads every string of i, v and x up to eight letters, the length of
  /// XXXVIIII, so the parser can accept nothing beyond the two forms.
  @Test
  func `exactly the standard and additive forms are accepted`() {
    var accepted: [Int: Int] = [:]
    var strings = [""]
    for _ in 1 ... 8 {
      strings = strings.flatMap { prefix in ["i", "v", "x"].map { prefix + $0 } }
      for numeral in strings {
        if let number = SearchNumber(numeral) {
          accepted[number.value, default: 0] += 1
        }
      }
    }
    let additive: Set = [4, 9, 14, 19, 24, 29, 34, 39]
    #expect(accepted == Dictionary(uniqueKeysWithValues: (1 ... 39).map { ($0, additive.contains($0) ? 2 : 1) }))
  }
}
