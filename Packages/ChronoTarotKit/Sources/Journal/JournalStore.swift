// MARK: - JournalStore

/// Where saved draws live. Features save and list through this protocol, never
/// through a storage type (ARCH-2).
public protocol JournalStore: Sendable {
  /// Saves `entry` as a new entry.
  ///
  /// It only ever adds. An entry whose `id` the journal already holds is
  /// refused with ``JournalError/duplicate``, and the entry already held is
  /// left as it was: a journal never loses an entry by having another
  /// written over it. Changing an entry, such as its note (#40), is an
  /// operation of its own, never `append` (#40, #54).
  func append(_ entry: JournalEntry) async throws(JournalError)

  /// Every saved entry, oldest first: in order of `drawnAt`, and entries
  /// drawn at the same instant in order of `id`, so the order never depends
  /// on how the store happens to hold them.
  func entries() async throws(JournalError) -> [JournalEntry]

  /// One page of the journal, newest first: at most `limit` entries,
  /// skipping the `offset` newest (FR-JRN-2).
  ///
  /// The order is exactly the reverse of ``entries()``: newest `drawnAt`
  /// first, and entries drawn at the same instant in descending order of
  /// `id`. So pages read one after another, with each `offset` the count
  /// already read, give every entry once, as long as nothing is saved in
  /// between. A page past the end is empty, as is any page whose `limit` is
  /// zero or less; neither throws. An `offset` below zero reads from the
  /// newest entry. Only the page's own entries are read, so a page of a
  /// long journal costs a page, not the journal.
  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry]
}

public extension JournalEntry {
  /// Whether `self` comes before `other` in the journal's order: oldest
  /// first, and at the same instant, by `id` (``JournalStore/entries()``).
  func precedes(_ other: JournalEntry) -> Bool {
    (drawnAt, id) < (other.drawnAt, other.id)
  }
}

public extension [JournalEntry] {
  /// The page of these entries, which are oldest first, that
  /// ``JournalStore/page(newestFirstFrom:limit:)`` describes: at most
  /// `limit` of them, newest first, after skipping the `offset` newest.
  /// Stores that hold every entry in memory page with it.
  func newestFirstPage(from offset: Int, limit: Int) -> [JournalEntry] {
    Array(reversed().dropFirst(Swift.max(offset, 0)).prefix(Swift.max(limit, 0)))
  }
}
