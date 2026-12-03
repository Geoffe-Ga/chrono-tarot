// MARK: - DeckProvenance

/// Where a deck's art came from and why it may be sold (DATA-6, ADR-0007).
public struct DeckProvenance: Hashable, Sendable {
  /// The work: who made it, and when and where it was first published.
  public let work: String

  /// The exact source of the scans: which printing, who scanned it, and where.
  public let source: String

  /// The basis on which the art may be sold.
  public let rights: String
}

extension DeckProvenance {
  init(_ object: StrictObject) throws {
    try object.rejectUnknownKeys(allowing: ["work", "source", "rights"])
    try self.init(work: object.value("work"), source: object.value("source"), rights: object.value("rights"))
  }
}
