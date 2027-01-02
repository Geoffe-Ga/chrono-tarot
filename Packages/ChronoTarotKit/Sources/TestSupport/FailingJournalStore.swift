public import Foundation
public import Journal

/// A journal whose every read and write fails, for testing how a feature
/// reports a journal it cannot use (ARCH-9, FR-DRAW-4).
public struct FailingJournalStore: JournalStore {
  // MARK: Lifecycle

  /// Creates a journal that always fails.
  public init() {
    // It has no state.
  }

  // MARK: Public

  public func append(_: JournalEntry) throws(JournalError) {
    throw .unavailable
  }

  public func entries() throws(JournalError) -> [JournalEntry] {
    throw .unavailable
  }

  public func page(newestFirstFrom _: Int, limit _: Int) throws(JournalError) -> [JournalEntry] {
    throw .unavailable
  }

  public func setNote(_: String?, forEntry _: UUID) throws(JournalError) -> JournalEntry {
    throw .unavailable
  }

  public func delete(_: Set<UUID>) throws(JournalError) {
    throw .unavailable
  }

  public func deleteAll() throws(JournalError) {
    throw .unavailable
  }

  public func count() throws(JournalError) -> Int {
    throw .unavailable
  }

  public func ids() throws(JournalError) -> Set<UUID> {
    throw .unavailable
  }

  public func holding(_: Set<UUID>) throws(JournalError) -> [JournalEntry] {
    throw .unavailable
  }

  public func dailyCards(drawnIn _: Range<Date>) throws(JournalError) -> [JournalEntry] {
    throw .unavailable
  }
}
