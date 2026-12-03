public import Foundation

/// The text every deck inherits: a title, meanings, keywords and a summary
/// for each position (docs/SPEC.md 8.2).
///
/// It is read from `base-text.json`: `{ "schemaVersion": 1, "cards": { … } }`,
/// with one entry per position identifier, each holding every field of
/// ``BaseEntry`` under the names a deck override uses. A position left out is
/// reported when a deck is resolved, not when the file is read.
public struct BaseText: Hashable, Sendable {
  // MARK: Public

  /// Decodes a `base-text.json`.
  ///
  /// - Throws: ``DeckDecodingError`` if the file is not in this format.
  public static func decode(from data: Data) throws(DeckDecodingError) -> Self {
    try JSONDocument.decode(BaseTextDocument.self, from: data).baseText
  }

  /// The base text of a position, if the file has it.
  public func entry(for position: CardPosition) -> BaseEntry? {
    entries[position]
  }

  // MARK: Internal

  let entries: [CardPosition: BaseEntry]
}
