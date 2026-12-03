public import DeckLibrary

/// A deck source that counts how often it is read, for proving the library
/// reads its packs once (docs/SPEC.md 2.3).
public actor CountingDeckSource: DeckSource {
  // MARK: Lifecycle

  /// Wraps `inner`, passing every read through to it.
  public init(wrapping inner: any DeckSource) {
    self.inner = inner
  }

  // MARK: Public

  /// How many times the packs were read, failed reads included.
  public private(set) var loads = 0

  /// The wrapped source's packs, or its error.
  public func packs() async throws(DeckLibraryError) -> [DeckPack] {
    loads += 1
    return try await inner.packs()
  }

  // MARK: Private

  private let inner: any DeckSource
}
