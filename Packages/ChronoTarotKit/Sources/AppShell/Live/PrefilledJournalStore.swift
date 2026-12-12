#if DEBUG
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
/// (docs/adr/0024).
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

  // MARK: Private

  private let inner: any JournalStore
  private let fixed: [JournalEntry]
}
#endif
