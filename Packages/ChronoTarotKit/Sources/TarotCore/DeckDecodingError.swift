// MARK: - DeckDecodingError

/// Why a deck file could not be read: its structure breaks the contract in
/// `schemas/deck.schema.json` (docs/SPEC.md 8.3 and 8.4, TOOL-3).
///
/// A case carries the text the file holds, so the message can quote it. The
/// content rules of docs/SPEC.md 8.5 are checked after decoding, and reported
/// as ``DeckValidationError``.
public enum DeckDecodingError: Error, Hashable, Sendable {
  /// The data is not JSON, or a value has the wrong type.
  case malformed

  /// A required field is absent. It carries the field's name.
  case missingField(String)

  /// An object holds a field the contract does not define, such as a typo.
  case unknownKey(String)

  /// The file is written in a schema version this app does not read.
  case unsupportedSchemaVersion(Int)

  /// The deck's structure is not `tarot78`.
  case unknownStructure(String)

  /// `access.kind` is neither `free` nor `premium`.
  case unknownAccessKind(String)

  /// A premium deck names no product identifier.
  case premiumWithoutProductID

  /// A free deck names a product identifier.
  case freeWithProductID

  /// A card key or preview card is not one of the 78 position identifiers.
  case unknownPosition(String)

  /// `previewCards` names a position more than once. It carries the position identifier.
  case duplicatePreviewCard(String)

  /// `groups` names a group that does not exist.
  case unknownGroup(String)

  /// `groups` leaves out one of the five groups.
  case missingGroup(CardGroup)

  /// A theme colour is not `#` followed by six hexadecimal digits.
  case invalidColor(String)

  /// The theme's gradient has no colours.
  case emptyGradient

  /// `aspectRatio` is not two positive integers.
  case invalidAspectRatio

  /// A card's order is negative. It carries the position identifier.
  case negativeOrder(String)
}

public extension DeckDecodingError {
  /// The rule's stable identifier, such as `unknown-key`.
  ///
  /// The deck tool (`scripts/deck validate`) names each failure by the same
  /// identifier, and `Fixtures/expectations.json` holds both to it.
  var rule: String {
    switch self {
    case .malformed: "malformed"
    case .missingField: "missing-field"
    case .unknownKey: "unknown-key"
    case .unsupportedSchemaVersion: "unsupported-schema-version"
    case .unknownStructure: "unknown-structure"
    case .unknownAccessKind: "unknown-access-kind"
    case .premiumWithoutProductID: "premium-without-product-id"
    case .freeWithProductID: "free-with-product-id"
    case .unknownPosition: "unknown-position"
    case .duplicatePreviewCard: "duplicate-preview-card"
    case .unknownGroup: "unknown-group"
    case .missingGroup: "missing-group"
    case .invalidColor: "invalid-color"
    case .emptyGradient: "empty-gradient"
    case .invalidAspectRatio: "invalid-aspect-ratio"
    case .negativeOrder: "negative-order"
    }
  }
}
