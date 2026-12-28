/// A deck the wearer chose and no longer owns, as they are told of it (IAP-4,
/// docs/adr/0039).
struct LostDeck: Hashable {
  /// Its identifier, from its manifest.
  let id: String

  /// Its name.
  let name: String

  /// The name of the deck in use instead.
  let inUse: String
}
