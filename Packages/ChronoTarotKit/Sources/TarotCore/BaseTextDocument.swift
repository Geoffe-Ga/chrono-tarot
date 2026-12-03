/// The top level of `base-text.json`, checked key by key.
struct BaseTextDocument: Decodable {
  // MARK: Lifecycle

  init(from decoder: any Decoder) throws {
    let object = try StrictObject(decoder)
    let version: Int = try object.value("schemaVersion")
    guard version == 1 else {
      throw DeckDecodingError.unsupportedSchemaVersion(version)
    }

    try object.rejectUnknownKeys(allowing: ["schemaVersion", "cards"])
    let cards = try object.object("cards")
    var entries: [CardPosition: BaseEntry] = [:]
    for key in cards.keys {
      try entries[CardPosition(identifier: key)] = try BaseEntry(cards.object(key))
    }
    self.baseText = BaseText(entries: entries)
  }

  // MARK: Internal

  let baseText: BaseText
}
