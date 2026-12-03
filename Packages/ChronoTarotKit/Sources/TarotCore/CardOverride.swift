// MARK: - CardOverride

/// The fields one deck replaces for one card (docs/SPEC.md 8.2).
///
/// A field left at `.inherit` keeps the base text's value.
public struct CardOverride: Hashable, Sendable {
  /// The card's title: inherited, removed (an untitled card), or replaced.
  public let title: OptionalOverride

  /// The card's numeral: inherited, removed (an unnumbered card), or replaced.
  public let numeral: OptionalOverride

  /// The card's place in its group's running order.
  public let order: FieldOverride<Int>

  /// The upright meaning.
  public let upright: FieldOverride<String>

  /// The reversed meaning.
  public let reversed: FieldOverride<String>

  /// The upright keywords.
  public let uprightKeywords: FieldOverride<[String]>

  /// The reversed keywords.
  public let reversedKeywords: FieldOverride<[String]>

  /// The one-line summary for small surfaces.
  public let summary: FieldOverride<String>
}

extension CardOverride {
  /// The fields an override may hold, as `schemas/deck.schema.json` names them.
  static let keys: Set = [
    "title", "numeral", "order", "upright", "reversed", "uprightKeywords", "reversedKeywords", "summary",
  ]

  /// No override: the card inherits everything.
  static let inheritAll = Self(
    title: .inherit,
    numeral: .inherit,
    order: .inherit,
    upright: .inherit,
    reversed: .inherit,
    uprightKeywords: .inherit,
    reversedKeywords: .inherit,
    summary: .inherit,
  )

  init(_ object: StrictObject, at position: CardPosition) throws {
    try object.rejectUnknownKeys(allowing: Self.keys)
    let order: FieldOverride<Int> = try object.field("order")
    if case let .replace(number) = order, number < 0 {
      throw DeckDecodingError.negativeOrder(position.rawValue)
    }
    try self.init(
      title: object.override("title"),
      numeral: object.override("numeral"),
      order: order,
      upright: object.field("upright"),
      reversed: object.field("reversed"),
      uprightKeywords: object.field("uprightKeywords"),
      reversedKeywords: object.field("reversedKeywords"),
      summary: object.field("summary"),
    )
  }
}
