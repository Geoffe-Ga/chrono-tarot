/// Where the deck library reads deck packs from (docs/SPEC.md 10.3, ADR-0006).
///
/// Version 1 reads packs bundled with the app (``BundleDeckSource``). The
/// library never assumes where the files live, so a source for downloaded
/// packs can be added without changing it. Tests use fixture packs.
public protocol DeckSource: Sendable {
  /// Every pack the source holds, in a stable order: the order the library
  /// lists decks in and chooses the default deck by.
  func packs() async throws(DeckLibraryError) -> [DeckPack]
}
