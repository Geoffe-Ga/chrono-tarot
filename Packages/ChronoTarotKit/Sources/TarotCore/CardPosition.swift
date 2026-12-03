// MARK: - CardPosition

/// One of the 78 positions every deck has, such as `major.08` (docs/SPEC.md 8.1).
///
/// A position names a slot, not the number printed on a card: `major.08` is
/// always Strength, whatever numeral and place in the order a deck gives it.
/// It is the same in every deck, so journal entries key on it.
public struct CardPosition: Hashable, Sendable, CaseIterable, RawRepresentable {
  // MARK: Lifecycle

  /// The position an identifier names, or `nil` if it names none.
  ///
  /// The number is always two digits: `major.08`, never `major.8`.
  public init?(rawValue: String) {
    let parts = rawValue.split(separator: ".", omittingEmptySubsequences: false)
    guard
      parts.count == 2,
      let named = CardGroup(rawValue: String(parts[0])),
      parts[1].count == 2,
      parts[1].allSatisfy({ $0.isASCII && $0.isNumber }),
      let parsed = Int(parts[1]),
      named.numbers.contains(parsed)
    else {
      return nil
    }

    self.init(group: named, number: parsed)
  }

  private init(group: CardGroup, number: Int) {
    self.group = group
    self.number = number
  }

  // MARK: Public

  /// Every position, in tarot order: the Major Arcana, then wands, cups,
  /// swords, and pentacles, each from its first number to its last.
  public static let allCases: [Self] = CardGroup.allCases.flatMap { group in
    group.numbers.map { Self(group: group, number: $0) }
  }

  /// The group the position belongs to.
  public let group: CardGroup

  /// The position's number within its group: 0 to 21 for the Major Arcana,
  /// 1 to 14 for a suit.
  public let number: Int

  /// The identifier, such as `major.08`.
  public var rawValue: String {
    let digits = number < 10 ? "0\(number)" : "\(number)"
    return "\(group.rawValue).\(digits)"
  }

  /// The rank of a minor position; `nil` for the Major Arcana.
  public var rank: Rank? {
    group == .major ? nil : Rank(rawValue: number)
  }

  /// The position's place in `allCases`, from 0 to 77.
  public var index: Int {
    let before = CardGroup.allCases.prefix { $0 != group }.reduce(0) { $0 + $1.numbers.count }
    return before + number - group.numbers.lowerBound
  }
}

extension CardPosition {
  /// The position a deck file names, or a typed error if it names none.
  init(identifier: String) throws(DeckDecodingError) {
    guard let position = Self(rawValue: identifier) else {
      throw .unknownPosition(identifier)
    }

    self = position
  }
}
