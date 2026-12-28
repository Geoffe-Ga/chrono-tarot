import DeckLibrary
import TestSupport

/// A catalog of three decks a test changes as it goes: which are owned, which
/// is active, whether it can be read, and whether its next answers are held.
actor ScriptedDeckChoosing: DeckChoosing {
  // MARK: Lifecycle

  init(owned: Set<String> = ["free", "bought"], failing: Bool = false) {
    self.owned = owned
    self.isFailing = failing
  }

  // MARK: Internal

  /// Every deck asked to be made active, in order, refused ones included.
  private(set) var asked: [String] = []

  /// The deck in use.
  private(set) var active = "free"

  /// How many answers are being held.
  var heldCount: Int {
    gate.heldCount
  }

  func decks() async throws(DeckLibraryError) -> [CatalogDeck] {
    // What is so now, even if the answer is held.
    let answer = ["free", "bought", "locked"].map { id in
      CatalogDeck(
        id: id,
        name: "The \(id) deck",
        isOwned: owned.contains(id),
        isActive: id == active,
        isChosen: id == active,
      )
    }
    let failing = isFailing
    await wait()
    guard !failing else {
      throw .noFreeDeck
    }

    return answer
  }

  /// No page of these decks is opened: ``DeckPageTests`` reads real packs.
  func preview(ofDeck id: String) throws(DeckLibraryError) -> DeckPreview {
    throw .deckNotFound(id)
  }

  func choose(deck id: String) async throws(DeckLibraryError) {
    asked.append(id)
    await wait()
    guard owned.contains(id) else {
      throw .deckNotOwned(id)
    }

    active = id
  }

  func setOwned(_ ids: Set<String>) {
    owned = ids
  }

  func setFailing(_ failing: Bool) {
    isFailing = failing
  }

  /// Holds every answer from now on, until each is released.
  func hold() {
    isHolding = true
  }

  /// Answers the oldest held request, and stops holding new ones.
  func releaseOldest() {
    isHolding = false
    gate.releaseOldest()
  }

  /// Answers the newest held request, and stops holding new ones.
  func releaseNewest() {
    isHolding = false
    gate.releaseNewest()
  }

  // MARK: Private

  private var owned: Set<String>
  private var isFailing: Bool
  private var isHolding = false
  private let gate = Gate()

  private func wait() async {
    if isHolding {
      await gate.hold()
    }
  }
}
