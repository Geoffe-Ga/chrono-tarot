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
    self.gates = succeeding.map { _ in Gate() }
  }

  // MARK: Internal

  /// How many requests are being held.
  var heldCount: Int {
    gates.count { $0.isHeld }
  }

  func activeDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    let call = calls
    calls += 1
    await gates[call].hold()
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
    gates[call].release()
  }

  // MARK: Private

  private let library: DeckLibrary
  private let succeeding: [Bool]
  /// One for each request, in the order they are made.
  private let gates: [Gate]
  private var calls = 0
}
