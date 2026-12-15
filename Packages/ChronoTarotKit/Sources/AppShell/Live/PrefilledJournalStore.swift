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
  /// However the two interleave, the merged list's first `offset + limit`
  /// entries are among the first `offset + limit` of each, so only that many
  /// are read from the wrapped store.
  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry] {
    let start = max(offset, 0)
    let saved = try await inner.page(newestFirstFrom: 0, limit: start + max(limit, 0))
    return (fixed + saved).sorted { $0.precedes($1) }.newestFirstPage(from: start, limit: limit)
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

  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    try await (fixed.filter { ids.contains($0.id) } + inner.holding(ids)).sorted { $0.precedes($1) }
  }

  // MARK: Private

  private let inner: any JournalStore
  private var fixed: [JournalEntry]
}
#endif
