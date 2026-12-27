import DeckLibrary
import Foundation
import TestSupport

/// A deck source that fails a set number of reads before it serves its packs,
/// or that holds every read until its task is cancelled, so a test can drive
/// the Draw model through a failed, recovered or cancelled deck load
/// (FR-DRAW-8).
actor ScriptedDeckSource: DeckSource {
  // MARK: Lifecycle

  init(_ script: Script) {
    self.script = script
  }

  // MARK: Internal

  /// What the source does when it is read.
  enum Script {
    /// The first `failures` reads fail; later reads serve `packs`.
    case failing(Int, then: [DeckPack])

    /// Every read waits until its task is cancelled, then fails, as a source
    /// that honours cancellation would.
    case waitingForCancellation

    /// The first read fails; every later read waits for cancellation, as
    /// `waitingForCancellation` does. A Retry of the failed deck is then
    /// still loading when its task is cancelled.
    case failingOnceThenWaitingForCancellation
  }

  /// The error a failing or cancelled read throws.
  static let failure = DeckLibraryError.sourceUnavailable(URL(filePath: "/scripted-failure"))

  /// How many times the packs were read.
  private(set) var reads = 0

  func packs() async throws(DeckLibraryError) -> [DeckPack] {
    reads += 1
    switch script {
    case let .failing(failures, packs):
      guard reads > failures else {
        throw Self.failure
      }

      return packs

    case .waitingForCancellation:
      await neverOpened.hold()
      throw Self.failure

    case .failingOnceThenWaitingForCancellation:
      if reads > 1 {
        await neverOpened.hold()
      }
      throw Self.failure
    }
  }

  // MARK: Private

  private let script: Script

  /// What a read that waits for cancellation is held at: only cancellation
  /// ends it.
  private let neverOpened = Gate()
}
