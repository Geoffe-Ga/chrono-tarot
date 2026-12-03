/// One of the five groups the 78 positions fall into (docs/SPEC.md 8.1).
///
/// The raw value is the prefix of the group's position identifiers. A deck
/// names each group in its own words (`groups` in `deck.json`).
public enum CardGroup: String, CaseIterable, Hashable, Sendable {
  /// The 22 Major Arcana, `major.00` to `major.21`.
  case major

  /// The suit of wands, `wands.01` to `wands.14`.
  case wands

  /// The suit of cups, `cups.01` to `cups.14`.
  case cups

  /// The suit of swords, `swords.01` to `swords.14`.
  case swords

  /// The suit of pentacles, `pentacles.01` to `pentacles.14`.
  case pentacles

  // MARK: Internal

  /// The numbers this group's positions carry.
  var numbers: ClosedRange<Int> {
    self == .major ? 0 ... 21 : 1 ... 14
  }
}
