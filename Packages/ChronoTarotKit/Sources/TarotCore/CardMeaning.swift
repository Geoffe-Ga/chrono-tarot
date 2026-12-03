/// What a card means in one orientation: the text and its keywords.
public struct CardMeaning: Hashable, Sendable {
  /// The meaning.
  public let text: String

  /// Three to six short keywords.
  public let keywords: [String]
}
