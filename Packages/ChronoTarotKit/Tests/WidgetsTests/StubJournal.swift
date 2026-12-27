import Foundation
import Journal
import Synchronization

/// A journal a test fills, empties or breaks between two reads. It counts
/// the reads and has no way to write, as `JournalReader` has none.
final class StubJournal: Sendable {
  // MARK: Lifecycle

  init(_ entries: [JournalEntry] = [], failure: JournalError? = nil) {
    self.state = Mutex(State(entries: entries, failure: failure))
  }

  // MARK: Internal

  /// The ranges of dates asked for so far.
  var reads: [Range<Date>] {
    state.withLock { $0.reads }
  }

  @Sendable
  func dailyCards(drawnIn dates: Range<Date>) throws(JournalError) -> [JournalEntry] {
    let answer = state.withLock { state -> Result<[JournalEntry], JournalError> in
      state.reads.append(dates)
      return state.failure.map { .failure($0) } ?? .success(state.entries.dailyCards(drawnIn: dates))
    }
    return try answer.get()
  }

  func hold(_ entries: [JournalEntry]) {
    state.withLock { $0.entries = entries }
  }

  // MARK: Private

  private struct State {
    var entries: [JournalEntry]
    var failure: JournalError?
    var reads: [Range<Date>] = []
  }

  private let state: Mutex<State>
}
