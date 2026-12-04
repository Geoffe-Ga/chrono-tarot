import DeckLibrary
import Foundation

/// A source that honours cancellation, as a future source for downloaded
/// packs might: it holds every read until the test releases it, and a read
/// whose task is cancelled while it is held fails at once.
actor CancellableDeckSource: DeckSource {
  // MARK: Lifecycle

  init(packs: [DeckPack]) {
    self.answer = packs
  }

  // MARK: Internal

  /// The error a cancelled read throws. A source can only throw
  /// ``DeckLibraryError``, so a cancellation looks like any other failure.
  static let cancelled = DeckLibraryError.sourceUnavailable(URL(filePath: "/cancelled-read"))

  /// How many times the packs were read.
  private(set) var calls = 0

  /// Whether any read is being held.
  var isHeld: Bool {
    held > 0
  }

  func packs() async throws(DeckLibraryError) -> [DeckPack] {
    calls += 1
    held += 1
    defer { held -= 1 }
    while !released {
      if Task.isCancelled {
        throw Self.cancelled
      }
      await Task.yield()
    }
    return answer
  }

  /// Lets every read, held now or made later, answer.
  func release() {
    released = true
  }

  // MARK: Private

  private let answer: [DeckPack]
  private var held = 0
  private var released = false
}
