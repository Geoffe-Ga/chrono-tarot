import DeckLibrary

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
    !gates.isEmpty
  }

  func packs() async throws(DeckLibraryError) -> [DeckPack] {
    calls += 1
    await withCheckedContinuation { gates.append($0) }
    return try outcome.get()
  }

  /// Lets every held read answer.
  func release() {
    for gate in gates {
      gate.resume()
    }
    gates = []
  }

  // MARK: Private

  private let outcome: Result<[DeckPack], DeckLibraryError>
  private var gates: [CheckedContinuation<Void, Never>] = []
}
