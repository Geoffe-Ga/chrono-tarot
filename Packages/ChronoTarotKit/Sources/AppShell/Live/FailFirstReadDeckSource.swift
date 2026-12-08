#if DEBUG
import DeckLibrary
import Foundation

/// A deck source whose first read fails as an unreadable bundle would, and
/// whose later reads pass through to the source it wraps. DeckLibrary logs
/// the failure, as it logs any other.
///
/// Only the Debug-only UI-test hook uses it (`DebugLaunchHooks`), so the
/// whole file is compiled out of Release.
actor FailFirstReadDeckSource: DeckSource {
  // MARK: Lifecycle

  init(wrapping inner: any DeckSource) {
    self.inner = inner
  }

  // MARK: Internal

  func packs() async throws(DeckLibraryError) -> [DeckPack] {
    reads += 1
    guard reads > 1 else {
      throw .sourceUnavailable(URL(filePath: "/ui-test-failed-deck-read"))
    }

    return try await inner.packs()
  }

  // MARK: Private

  private let inner: any DeckSource
  private var reads = 0
}
#endif
