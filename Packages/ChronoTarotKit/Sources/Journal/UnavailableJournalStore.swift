public import Foundation

/// The journal the app runs with when its store cannot be opened: every read
/// and write fails with ``JournalError/unavailable``.
///
/// The failure reaches the wearer the way any journal failure does: a draw
/// is shown and said not to be saved (FR-DRAW-4), and the Journal says it
/// cannot be read. The store's file is never touched, so nothing is deleted
/// or reset (NFR-9). How the app explains this, and whether it retries, is
/// #42's.
public struct UnavailableJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A journal that cannot be used.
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

  public func holding(_: Set<UUID>) throws(JournalError) -> [JournalEntry] {
    throw .unavailable
  }
}
