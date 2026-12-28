import DeckLibrary
import TestSupport

/// A library whose attributions fail until a test lets them be read, and
/// which can hold an answer.
actor ScriptedDeckCrediting: DeckCrediting {
  // MARK: Lifecycle

  init(failing: Bool = false) {
    self.isFailing = failing
  }

  // MARK: Internal

  /// How many answers are being held.
  var heldCount: Int {
    gate.heldCount
  }

  func attributions() async throws(DeckLibraryError) -> [DeckAttribution] {
    let failing = isFailing
    if isHolding {
      await gate.hold()
    }
    guard !failing else {
      throw .noFreeDeck
    }

    return try await DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck")).attributions()
  }

  func setFailing(_ failing: Bool) {
    isFailing = failing
  }

  /// Holds every answer from now on.
  func hold() {
    isHolding = true
  }

  // MARK: Private

  private var isFailing: Bool
  private var isHolding = false
  private let gate = Gate()
}
