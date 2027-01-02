public import Foundation
public import Journal

/// A journal whose first reads or writes fail and whose later ones succeed,
/// for testing that a feature clears a failure once the journal recovers
/// (ARCH-9, FR-DRAW-4).
///
/// Reads and writes share one count: with `failures: 1`, whichever call comes
/// first fails, and every call after it works on an in-memory list.
public actor RecoveringJournalStore: JournalStore {
  // MARK: Lifecycle

  /// Creates a journal that fails its first `failures` calls.
  public init(failures: Int) {
    self.failures = failures
  }

  // MARK: Public

  public func append(_ entry: JournalEntry) throws(JournalError) {
    try failIfDue()
    saved.append(entry)
  }

  public func entries() throws(JournalError) -> [JournalEntry] {
    try failIfDue()
    return saved
  }

  /// A page of what it was given, taken as oldest first, newest first. A
  /// page read counts toward the failures as any other call does.
  public func page(newestFirstFrom offset: Int, limit: Int) throws(JournalError) -> [JournalEntry] {
    try failIfDue()
    return saved.newestFirstPage(from: offset, limit: limit)
  }

  /// Sets the note as the journal's stores do, once its failures are
  /// spent: cleaned, and refused as missing for an entry it does not hold.
  public func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    try failIfDue()
    guard let index = saved.firstIndex(where: { $0.id == id }) else {
      throw .missing
    }

    saved[index] = saved[index].withNote(note)
    return saved[index]
  }

  public func delete(_ ids: Set<UUID>) throws(JournalError) {
    try failIfDue()
    saved.removeAll { ids.contains($0.id) }
  }

  public func deleteAll() throws(JournalError) {
    try failIfDue()
    saved.removeAll()
  }

  public func count() throws(JournalError) -> Int {
    try failIfDue()
    return saved.count
  }

  public func ids() throws(JournalError) -> Set<UUID> {
    try failIfDue()
    return Set(saved.map(\.id))
  }

  public func holding(_ ids: Set<UUID>) throws(JournalError) -> [JournalEntry] {
    try failIfDue()
    return saved.filter { ids.contains($0.id) }.sorted { $0.precedes($1) }
  }

  public func dailyCards(drawnIn dates: Range<Date>) throws(JournalError) -> [JournalEntry] {
    try failIfDue()
    return saved.dailyCards(drawnIn: dates).sorted { $0.precedes($1) }
  }

  // MARK: Private

  private let failures: Int
  private var calls = 0
  private var saved: [JournalEntry] = []

  private func failIfDue() throws(JournalError) {
    calls += 1
    if calls <= failures {
      throw .unavailable
    }
  }
}
