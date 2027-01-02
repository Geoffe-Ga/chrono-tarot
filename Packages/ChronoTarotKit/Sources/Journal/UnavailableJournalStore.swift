public import Foundation

/// The journal the app runs with when its store cannot be opened: every read
/// and write fails with ``JournalError/unopenable``.
///
/// The app runs on without its journal (NFR-9): a draw is shown and said not
/// to be saved (FR-DRAW-4), Reference works as ever, and the Journal says
/// the journal could not be opened and has not been changed. The store's
/// file is never touched, so nothing is deleted or reset, and the next
/// launch tries to open it again.
public struct UnavailableJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A journal that cannot be used.
  public init() {
    // It has no state.
  }

  // MARK: Public

  public func append(_: JournalEntry) throws(JournalError) {
    throw .unopenable
  }

  public func entries() throws(JournalError) -> [JournalEntry] {
    throw .unopenable
  }

  public func page(newestFirstFrom _: Int, limit _: Int) throws(JournalError) -> [JournalEntry] {
    throw .unopenable
  }

  public func setNote(_: String?, forEntry _: UUID) throws(JournalError) -> JournalEntry {
    throw .unopenable
  }

  public func delete(_: Set<UUID>) throws(JournalError) {
    throw .unopenable
  }

  public func deleteAll() throws(JournalError) {
    throw .unopenable
  }

  public func count() throws(JournalError) -> Int {
    throw .unopenable
  }

  public func ids() throws(JournalError) -> Set<UUID> {
    throw .unopenable
  }

  public func holding(_: Set<UUID>) throws(JournalError) -> [JournalEntry] {
    throw .unopenable
  }

  public func dailyCards(drawnIn _: Range<Date>) throws(JournalError) -> [JournalEntry] {
    throw .unopenable
  }
}
