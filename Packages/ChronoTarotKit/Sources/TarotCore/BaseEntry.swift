// MARK: - BaseEntry

/// The base text of one position, which every deck inherits unless it
/// overrides a field (docs/SPEC.md 8.2).
public struct BaseEntry: Hashable, Sendable {
  /// The title, such as "The Fool".
  public let title: String

  /// The upright meaning.
  public let upright: String

  /// The reversed meaning.
  public let reversed: String

  /// The upright keywords.
  public let uprightKeywords: [String]

  /// The reversed keywords.
  public let reversedKeywords: [String]

  /// The one-line summary for small surfaces.
  public let summary: String
}

extension BaseEntry {
  init(_ object: StrictObject) throws {
    try object.rejectUnknownKeys(allowing: [
      "title", "upright", "reversed", "uprightKeywords", "reversedKeywords", "summary",
    ])
    try self.init(
      title: object.value("title"),
      upright: object.value("upright"),
      reversed: object.value("reversed"),
      uprightKeywords: object.value("uprightKeywords"),
      reversedKeywords: object.value("reversedKeywords"),
      summary: object.value("summary"),
    )
  }
}
