public import Foundation

/// A journal held in memory, gone when the app quits.
///
/// Feature and service tests use it (QE-7). The app saves to
/// ``SwiftDataJournalStore``, and the journal's own tests use that store over
/// an in-memory container. Both keep the order ``JournalStore/entries()``
/// promises.
public actor InMemoryJournalStore: JournalStore {
  // MARK: Lifecycle

  /// Creates an empty journal.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  public func append(_ entry: JournalEntry) throws(JournalError) {
    guard !saved.contains(where: { $0.id == entry.id }) else {
      throw .duplicate
    }

    saved.append(entry)
  }

  public func entries() -> [JournalEntry] {
    saved.sorted { $0.precedes($1) }
  }

  public func page(newestFirstFrom offset: Int, limit: Int) -> [JournalEntry] {
    entries().newestFirstPage(from: offset, limit: limit)
  }

  public func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    guard let index = saved.firstIndex(where: { $0.id == id }) else {
      throw .missing
    }

    saved[index] = saved[index].withNote(note)
    return saved[index]
  }

  public func delete(_ ids: Set<UUID>) {
    saved.removeAll { ids.contains($0.id) }
  }

  public func deleteAll() {
    saved.removeAll()
  }

  public func count() -> Int {
    saved.count
  }

  public func ids() -> Set<UUID> {
    Set(saved.map(\.id))
  }

  public func holding(_ ids: Set<UUID>) -> [JournalEntry] {
    entries().filter { ids.contains($0.id) }
  }

  public func dailyCards(drawnIn dates: Range<Date>) -> [JournalEntry] {
    entries().dailyCards(drawnIn: dates)
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
}
