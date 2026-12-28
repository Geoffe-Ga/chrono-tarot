/// What About reads from the deck library: whose art the app carries
/// (REL-6). It has no draw, no choice of deck and no answer about what the
/// wearer owns.
///
/// ``DeckLibrary`` conforms, and the composition root hands its one library
/// to About (ARCH-5).
public protocol DeckCrediting: Sendable {
  /// The attribution of every deck in the app, in the source's order, owned
  /// or not: the art ships in the app whoever has bought it (docs/adr/0006).
  ///
  /// - Throws: why the packs could not be loaded.
  func attributions() async throws(DeckLibraryError) -> [DeckAttribution]
}
