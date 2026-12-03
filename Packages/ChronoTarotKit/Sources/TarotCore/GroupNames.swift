// MARK: - GroupNames

/// A deck's name for each of the five groups, such as "Bâtons" for wands.
public struct GroupNames: Hashable, Sendable {
  // MARK: Public

  /// The deck's name for a group.
  public subscript(group: CardGroup) -> String {
    switch group {
    case .major: major
    case .wands: wands
    case .cups: cups
    case .swords: swords
    case .pentacles: pentacles
    }
  }

  // MARK: Internal

  let major: String
  let wands: String
  let cups: String
  let swords: String
  let pentacles: String
}

extension GroupNames {
  init(_ object: StrictObject) throws {
    if let unknown = object.keys.first(where: { CardGroup(rawValue: $0) == nil }) {
      throw DeckDecodingError.unknownGroup(unknown)
    }
    if let missing = CardGroup.allCases.first(where: { !object.contains($0.rawValue) }) {
      throw DeckDecodingError.missingGroup(missing)
    }
    try self.init(
      major: object.value(CardGroup.major.rawValue),
      wands: object.value(CardGroup.wands.rawValue),
      cups: object.value(CardGroup.cups.rawValue),
      swords: object.value(CardGroup.swords.rawValue),
      pentacles: object.value(CardGroup.pentacles.rawValue),
    )
  }
}
