/// One field of a deck's provenance record (DATA-6).
public enum ProvenanceField: CaseIterable, Hashable, Sendable {
  /// The work.
  case work

  /// The source of the scans.
  case source

  /// The basis on which the art may be sold.
  case rights
}
