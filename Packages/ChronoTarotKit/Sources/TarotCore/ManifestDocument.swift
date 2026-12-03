/// The top level of `deck.json`, checked key by key.
struct ManifestDocument: Decodable {
  // MARK: Lifecycle

  init(from decoder: any Decoder) throws {
    let object = try StrictObject(decoder)
    let version: Int = try object.value("schemaVersion")
    guard version == 1 else {
      throw DeckDecodingError.unsupportedSchemaVersion(version)
    }

    try object.rejectUnknownKeys(allowing: Self.keys)
    let structure: String = try object.value("structure")
    guard structure == "tarot78" else {
      throw DeckDecodingError.unknownStructure(structure)
    }

    let previewCards: [String] = try object.value("previewCards")
    self.manifest = try DeckManifest(
      id: object.value("id"),
      name: object.value("name"),
      access: DeckAccess(object.object("access")),
      aspectRatio: AspectRatio(object.value("aspectRatio")),
      theme: DeckTheme(object.object("theme")),
      groups: GroupNames(object.object("groups")),
      previewCards: previewCards.map(Self.position),
      provenance: DeckProvenance(object.object("provenance")),
      cards: object.contains("cards") ? Self.overrides(object.object("cards")) : [:],
    )
  }

  // MARK: Internal

  let manifest: DeckManifest

  // MARK: Private

  private static let keys: Set = [
    "schemaVersion", "id", "name", "structure", "access", "aspectRatio", "theme", "groups", "previewCards",
    "provenance", "cards",
  ]

  private static func position(_ identifier: String) throws(DeckDecodingError) -> CardPosition {
    guard let position = CardPosition(rawValue: identifier) else {
      throw .unknownPosition(identifier)
    }

    return position
  }

  private static func overrides(_ cards: StrictObject) throws -> [CardPosition: CardOverride] {
    var overrides: [CardPosition: CardOverride] = [:]
    for key in cards.keys {
      let position = try position(key)
      overrides[position] = try CardOverride(cards.object(key), at: position)
    }
    return overrides
  }
}
