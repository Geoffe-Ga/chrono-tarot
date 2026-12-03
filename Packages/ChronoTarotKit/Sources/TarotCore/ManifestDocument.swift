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
      previewCards: Self.previewCards(previewCards),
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

  /// The preview cards, each a position and none repeated (`uniqueItems` in the schema).
  private static func previewCards(_ identifiers: [String]) throws -> [CardPosition] {
    let positions = try identifiers.map(CardPosition.init(identifier:))
    var seen: Set<CardPosition> = []
    if let repeated = positions.first(where: { !seen.insert($0).inserted }) {
      throw DeckDecodingError.duplicatePreviewCard(repeated.rawValue)
    }
    return positions
  }

  private static func overrides(_ cards: StrictObject) throws -> [CardPosition: CardOverride] {
    var overrides: [CardPosition: CardOverride] = [:]
    for key in cards.keys {
      let position = try CardPosition(identifier: key)
      overrides[position] = try CardOverride(cards.object(key), at: position)
    }
    return overrides
  }
}
