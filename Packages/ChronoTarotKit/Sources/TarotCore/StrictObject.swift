/// A JSON object read field by field, the way the deck contract demands:
/// a missing field and an unknown key are typed errors, and an explicit `null`
/// is told apart from an absent field.
struct StrictObject {
  // MARK: Lifecycle

  init(_ decoder: any Decoder) throws {
    try self.init(decoder.container(keyedBy: JSONKey.self))
  }

  private init(_ container: KeyedDecodingContainer<JSONKey>) {
    self.container = container
  }

  // MARK: Internal

  /// The object's keys, sorted so errors name the same key on every platform.
  var keys: [String] {
    container.allKeys.map(\.stringValue).sorted()
  }

  /// Throws if the object holds a key outside `allowed`.
  func rejectUnknownKeys(allowing allowed: Set<String>) throws {
    if let unknown = keys.first(where: { !allowed.contains($0) }) {
      throw DeckDecodingError.unknownKey(unknown)
    }
  }

  /// Whether the object holds `key`, even with a `null` value.
  func contains(_ key: String) -> Bool {
    container.contains(JSONKey(key))
  }

  /// A required field's value.
  func value<Value: Decodable>(_ key: String) throws -> Value {
    guard contains(key) else {
      throw DeckDecodingError.missingField(key)
    }

    return try container.decode(Value.self, forKey: JSONKey(key))
  }

  /// An optional field's value. `null` is not a value, so it is an error.
  func valueIfPresent<Value: Decodable>(_ key: String) throws -> Value? {
    contains(key) ? try container.decode(Value.self, forKey: JSONKey(key)) : nil
  }

  /// An override of a field every card has: absent inherits. `null` is an error.
  func field<Value: Decodable>(_ key: String) throws -> FieldOverride<Value> {
    try valueIfPresent(key).map(FieldOverride.replace) ?? .inherit
  }

  /// A field where `null` means "none": absent inherits, `null` removes.
  func override(_ key: String) throws -> OptionalOverride {
    guard contains(key) else {
      return .inherit
    }

    if try container.decodeNil(forKey: JSONKey(key)) {
      return .remove
    }
    return try .replace(container.decode(String.self, forKey: JSONKey(key)))
  }

  /// A required field that is itself an object.
  func object(_ key: String) throws -> Self {
    guard contains(key) else {
      throw DeckDecodingError.missingField(key)
    }

    return try Self(container.nestedContainer(keyedBy: JSONKey.self, forKey: JSONKey(key)))
  }

  // MARK: Private

  private let container: KeyedDecodingContainer<JSONKey>
}
