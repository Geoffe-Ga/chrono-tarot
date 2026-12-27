import DeckLibrary
import TarotCore

/// Browsing that says `lost` is the active deck whatever the library says,
/// as if the wearer lost it just after it was read, and that may fail to
/// read the previews.
struct LostDeckBrowsing: DeckBrowsing {
  let library: DeckLibrary
  let lost: ResolvedDeck
  var hidesPreviews = false

  func activeDeck() -> ResolvedDeck {
    lost
  }

  func lockedDecks() async throws(DeckLibraryError) -> [DeckPreview] {
    guard !hidesPreviews else {
      throw .noFreeDeck
    }

    return try await library.lockedDecks()
  }

  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    try await library.images(inDeck: id)
  }
}
