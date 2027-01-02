#if DEBUG
import Foundation
import Journal

/// A journal that already holds fixed entries, listed with whatever the store
/// it wraps saves, so a UI test can open the Journal on an entry it never
/// drew: a reversed one, without seeding the draw (QE-8).
///
/// The fixed entries are held here, never written to the wrapped store, so
/// making one needs no `await` and no write can half-finish. The store
/// contract holds across both (``JournalStore``): `entries()` lists them
/// together in the journal's order, and `append` refuses a fixed entry's id
/// as ``JournalError/duplicate``, as it refuses one the wrapped store holds
/// (docs/adr/0024). A note set on a fixed entry, and a delete of one, change
/// it here, so a UI test can edit and delete the entry it opened on; a
/// delete reaches the wrapped store first, and a fixed entry leaves only
/// once it has succeeded.
///
/// Only the Debug-only UI-test hook uses it (`DebugLaunchHooks`), so the
/// whole file is compiled out of Release.
actor PrefilledJournalStore: JournalStore {
  // MARK: Lifecycle

  /// A journal holding `entries` ahead of anything saved to `inner`.
  init(wrapping inner: any JournalStore, entries: [JournalEntry]) {
    self.inner = inner
    self.fixed = entries
  }

  // MARK: Internal

  func append(_ entry: JournalEntry) async throws(JournalError) {
    guard !fixed.contains(where: { $0.id == entry.id }) else {
      throw .duplicate
    }

    try await inner.append(entry)
  }

  func entries() async throws(JournalError) -> [JournalEntry] {
    try await (fixed + inner.entries()).sorted { $0.precedes($1) }
  }

  /// A page of the fixed entries and the saved ones together, newest first,
  /// in the journal's order (``JournalStore/page(newestFirstFrom:limit:)``).
  ///
  /// However the two interleave, at most every fixed entry comes before the
  /// page, so all but that many of the `offset` entries skipped are the
  /// wrapped store's newest. They are skipped there, unread, and the page
  /// lies within the next `limit` saved entries and one more for each fixed
  /// one, however deep it is (re: #183).
  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry] {
    let own = fixed
    let start = max(offset, 0)
    let unread = max(start - own.count, 0)
    let wanted = min(max(limit, 0), .max - own.count) + own.count
    let saved = try await inner.page(newestFirstFrom: unread, limit: wanted)
    return (own + saved).sorted { $0.precedes($1) }.newestFirstPage(from: start - unread, limit: limit)
  }

  /// A fixed entry's note changes here, so a UI test can edit the entry it
  /// opened; any other goes to the wrapped store.
  func setNote(_ note: String?, forEntry id: UUID) async throws(JournalError) -> JournalEntry {
    guard let index = fixed.firstIndex(where: { $0.id == id }) else {
      return try await inner.setNote(note, forEntry: id)
    }

    fixed[index] = fixed[index].withNote(note)
    return fixed[index]
  }

  /// Deletes from the wrapped store first, so the fixed entries go only
  /// once it has, and a failed delete deletes none.
  func delete(_ ids: Set<UUID>) async throws(JournalError) {
    try await inner.delete(ids)
    fixed.removeAll { ids.contains($0.id) }
  }

  func deleteAll() async throws(JournalError) {
    try await inner.deleteAll()
    fixed.removeAll()
  }

  func count() async throws(JournalError) -> Int {
    try await fixed.count + inner.count()
  }

  func ids() async throws(JournalError) -> Set<UUID> {
    try await inner.ids().union(fixed.map(\.id))
  }

  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    try await (fixed.filter { ids.contains($0.id) } + inner.holding(ids)).sorted { $0.precedes($1) }
  }

  func dailyCards(drawnIn dates: Range<Date>) async throws(JournalError) -> [JournalEntry] {
    try await (fixed.dailyCards(drawnIn: dates) + inner.dailyCards(drawnIn: dates)).sorted { $0.precedes($1) }
  }

  // MARK: Private

  private let inner: any JournalStore
  private var fixed: [JournalEntry]
}
#endif
