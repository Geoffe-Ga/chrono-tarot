/// The numerals a card carries when its deck does not override them.
enum StandardOrder {
  /// The Major Arcana carry Roman numerals, with "0" for the Fool
  /// (FR-REF-3). Minor cards carry none: they show their title only.
  static func numeral(of position: CardPosition) -> String? {
    position.group == .major ? roman(position.number) : nil
  }

  /// `number` in Roman numerals, or "0" for zero. Written in the standard
  /// form from 0 to 39, enough for the 22 Major Arcana; above that the tens
  /// simply repeat. Search reads a deck's numeral back to its value with
  /// ``SearchNumber``, which also reads the additive form.
  static func roman(_ number: Int) -> String {
    var remaining = number
    var numeral = ""
    for (value, symbol) in [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")] {
      while remaining >= value {
        numeral += symbol
        remaining -= value
      }
    }
    return numeral.isEmpty ? "0" : numeral
  }
}
