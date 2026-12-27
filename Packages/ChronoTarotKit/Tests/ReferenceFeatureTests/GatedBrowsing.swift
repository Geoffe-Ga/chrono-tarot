import DeckLibrary
import TarotCore
import TestSupport

/// Browsing that holds each request for the active deck until the test
/// releases it, then answers it with the fixture deck or, when the script
/// says so, a failure. A test can then cancel a load, or overtake it with
/// another, while it waits.
actor GatedBrowsing: DeckBrowsing {
  // MARK: Lifecycle

  /// Answers the n-th request with the fixture deck if `succeeding[n]`, and
  /// with ``DeckLibraryError/noFreeDeck`` otherwise.
  init(succeeding: [Bool]) throws(DeckLibraryError) {
    self.library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    self.succeeding = succeeding
  }

  // MARK: Internal

  /// How many requests are being held.
  var heldCount: Int {
    held.count
  }

  func activeDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    let call = calls
    calls += 1
    await withCheckedContinuation { held[call] = $0 }
    guard succeeding[call] else {
      throw .noFreeDeck
    }

    return try await library.activeDeck()
  }

  func lockedDecks() async throws(DeckLibraryError) -> [DeckPreview] {
    try await library.lockedDecks()
  }

  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    try await library.images(inDeck: id)
  }

  /// Lets the n-th request answer.
  func release(_ call: Int) {
    held.removeValue(forKey: call)?.resume()
  }

  // MARK: Private

  private let library: DeckLibrary
  private let succeeding: [Bool]
  private var calls = 0
  private var held: [Int: CheckedContinuation<Void, Never>] = [:]
}
