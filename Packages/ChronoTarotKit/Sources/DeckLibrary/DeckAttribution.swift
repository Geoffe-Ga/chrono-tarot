public import TarotCore

/// Where a deck's art comes from, as About credits it (REL-6): the deck's
/// name, the work, and the source of its scans, each in the words of its
/// manifest's provenance (DATA-6).
public struct DeckAttribution: Hashable, Sendable, Identifiable {
  // MARK: Lifecycle

  /// What `manifest` says of its deck's art.
  public init(_ manifest: DeckManifest) {
    self.id = manifest.id
    self.name = manifest.name
    self.work = manifest.provenance.work
    self.source = manifest.provenance.source
  }

  // MARK: Public

  /// The deck's identifier.
  public let id: String

  /// The deck's name.
  public let name: String

  /// What the art is: who made it, and when it was first published.
  public let work: String

  /// Where the scans came from. It may hold a web address.
  public let source: String
}
