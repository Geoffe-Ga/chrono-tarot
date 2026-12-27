import DeckLibrary
import TestSupport

// MARK: - GatedDeckSource

/// A source that holds every read until the test releases it, so a test can
/// make a second request while the first load is still in the source.
actor GatedDeckSource: DeckSource {
  // MARK: Lifecycle

  init(_ outcome: Result<[DeckPack], DeckLibraryError>) {
    self.outcome = outcome
  }

  // MARK: Internal

  /// How many times the packs were read.
  private(set) var calls = 0

  /// Whether any read is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  func packs() async throws(DeckLibraryError) -> [DeckPack] {
    calls += 1
    await gate.hold()
    return try outcome.get()
  }

  /// Lets every held read answer.
  func release() {
    gate.release()
  }

  // MARK: Private

  private let outcome: Result<[DeckPack], DeckLibraryError>
  private let gate = Gate()
}
