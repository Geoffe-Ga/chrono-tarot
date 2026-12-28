import DeckLibrary
import TestSupport

/// A catalog of one free deck and two premium ones that a test changes as it
/// goes: which are owned, which is chosen, and whether it can be read.
actor ScriptedCatalog: DeckChoosing {
  // MARK: Lifecycle

  init(owned: Set<String> = [], chosen: String? = nil) {
    self.owned = owned
    self.chosen = chosen
  }

  // MARK: Internal

  static let premium = "premium"
  static let other = "other"

  /// Whether a read is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  func decks() async throws(DeckLibraryError) -> [CatalogDeck] {
    // What is so now, even if the answer is held.
    let read = catalog()
    let failure = error
    if isHolding {
      await gate.hold(pastCancellation: true)
    }
    if let failure {
      throw failure
    }

    return read
  }

  /// The notice opens no page.
  func preview(ofDeck id: String) throws(DeckLibraryError) -> DeckPreview {
    throw .deckNotFound(id)
  }

  /// The notice chooses nothing: a test sets the choice itself.
  func choose(deck id: String) throws(DeckLibraryError) {
    throw .deckNotFound(id)
  }

  func set(owned: Set<String>, chosen: String?) {
    self.owned = owned
    self.chosen = chosen
  }

  /// Has every read fail with `error` from now on, or none.
  func fail(_ error: DeckLibraryError?) {
    self.error = error
  }

  /// Holds every read from now on, with what was so when it was made, even
  /// once its task is cancelled.
  func hold() {
    isHolding = true
  }

  func release() {
    isHolding = false
    gate.release()
  }

  // MARK: Private

  private var owned: Set<String>
  private var chosen: String?
  private var error: DeckLibraryError?
  private var isHolding = false
  private let gate = Gate()

  private func catalog() -> [CatalogDeck] {
    let usable = chosen.flatMap { owned.contains($0) ? $0 : nil } ?? "free"
    return ["free", Self.premium, Self.other].map { id in
      CatalogDeck(
        id: id,
        name: "The \(id) deck",
        isOwned: id == "free" || owned.contains(id),
        isActive: id == usable,
        isChosen: id == chosen,
      )
    }
  }
}
