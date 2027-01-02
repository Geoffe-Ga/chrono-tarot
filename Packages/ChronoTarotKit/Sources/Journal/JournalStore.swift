public import Foundation
import TarotCore

// MARK: - JournalStore

/// Where saved draws live. Features save and list through this protocol, never
/// through a storage type (ARCH-2).
public protocol JournalStore: Sendable {
  /// Saves `entry` as a new entry.
  ///
  /// It only ever adds. An entry whose `id` the journal already holds is
  /// refused with ``JournalError/duplicate``, and the entry already held is
  /// left as it was: a journal never loses an entry by having another
  /// written over it. Changing an entry's note is an operation of its own,
  /// ``setNote(_:forEntry:)``, never `append`.
  func append(_ entry: JournalEntry) async throws(JournalError)

  /// Replaces the note of the entry with `id` by `note`, cleaned
  /// (``JournalEntry/withNote(_:)``), and returns the entry as it is now
  /// saved. A `nil` note, or one that cleans to nothing, deletes the note
  /// (FR-JRN-4). The store cleans it, so a note of at most 500 characters
  /// holds for every caller (docs/SPEC.md 8.6).
  ///
  /// Nothing else about the entry changes, nor its place in the journal.
  /// An `id` the journal does not hold is refused with
  /// ``JournalError/missing``, and nothing is written.
  func setNote(_ note: String?, forEntry id: UUID) async throws(JournalError) -> JournalEntry

  /// Deletes the entries whose ids are in `ids`, all or none (FR-JRN-5,
  /// FR-JRN-6). An id the journal does not hold is ignored, so deleting an
  /// entry already gone, or no entries, does nothing and does not throw.
  /// Only the wearer deletes: the journal never removes an entry by itself
  /// (NFR-9).
  func delete(_ ids: Set<UUID>) async throws(JournalError)

  /// Deletes every entry the journal holds when it runs, all or none
  /// (FR-JRN-7). The journal goes on taking new entries afterwards.
  func deleteAll() async throws(JournalError)

  /// How many entries the journal holds: all of them, not a page, so a
  /// confirmation to delete all can state the count (FR-JRN-7).
  func count() async throws(JournalError) -> Int

  /// The id of every entry the journal holds when it runs, so the Journal can
  /// choose them all, pages not loaded included (FR-JRN-6). One whose row
  /// this version cannot read is among them. SwiftData reads the whole of
  /// every row to answer, so it costs about what ``entries()`` does: ask only
  /// when the wearer wants them all (re: #279).
  func ids() async throws(JournalError) -> Set<UUID>

  /// The entries among `ids` that the journal holds, as they are saved now,
  /// oldest first, as ``entries()`` orders them. IDs it does not hold are
  /// left out. Only those entries are read, never the whole journal, so the
  /// Journal can check that an open detail's entry still exists, and read
  /// its note as now saved, at the cost of that entry alone (re: #182).
  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry]

  /// The cards of the day drawn from the start of `dates` up to but not
  /// including its end, oldest first, as ``entries()`` orders them
  /// (FR-DAY-1). Ordinary draws are never among them. Only those entries are
  /// read, in one read, however long the journal is, so asking whether
  /// today's card exists costs that card alone (docs/adr/0032).
  func dailyCards(drawnIn dates: Range<Date>) async throws(JournalError) -> [JournalEntry]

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

  /// This entry with its note replaced by `note` cleaned by
  /// `NoteSanitizer`, or with no note when `note` is `nil` or cleans to
  /// nothing (FR-JRN-4). Every other field is kept. Every store keeps a
  /// note through it, so each keeps the same note for the same text.
  func withNote(_ note: String?) -> JournalEntry {
    JournalEntry(
      id: id,
      position: position,
      orientation: orientation,
      drawnAt: drawnAt,
      timeZoneID: timeZoneID,
      deckID: deckID,
      deckName: deckName,
      cardTitle: cardTitle,
      meaning: meaning,
      kind: kind,
      note: note.flatMap(NoteSanitizer.note(from:)),
    )
  }
}

public extension [JournalEntry] {
  /// The cards of the day among these entries that
  /// ``JournalStore/dailyCards(drawnIn:)`` describes, in their own order.
  /// Stores that hold every entry in memory answer with it.
  func dailyCards(drawnIn dates: Range<Date>) -> [JournalEntry] {
    filter { $0.kind == .daily && dates.contains($0.drawnAt) }
  }

  /// The page of these entries, which are oldest first, that
  /// ``JournalStore/page(newestFirstFrom:limit:)`` describes: at most
  /// `limit` of them, newest first, after skipping the `offset` newest.
  /// Stores that hold every entry in memory page with it.
  func newestFirstPage(from offset: Int, limit: Int) -> [JournalEntry] {
    Array(reversed().dropFirst(Swift.max(offset, 0)).prefix(Swift.max(limit, 0)))
  }
}
