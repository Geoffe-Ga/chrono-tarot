import Foundation

/// Decodes a deck file, so that every failure leaves as a ``DeckDecodingError``
/// and no raw `DecodingError` escapes the module (ARCH-9).
enum JSONDocument {
  static func decode<Document: Decodable>(
    _: Document.Type,
    from data: Data,
  ) throws(DeckDecodingError) -> Document {
    do {
      return try JSONDecoder().decode(Document.self, from: data)
    } catch let error as DeckDecodingError {
      throw error
    } catch {
      throw .malformed
    }
  }
}
