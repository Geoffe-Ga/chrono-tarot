import Foundation
import Journal

/// A journal that holds its first save until the test releases it, so a test
/// can look at the Draw area while the drawn card is still being saved
/// (FR-DRAW-4).
actor GatedJournalStore: JournalStore {
  // MARK: Internal

  /// Whether the first save is being held.
  var isHeld: Bool {
    gate != nil
  }

  func append(_ entry: JournalEntry) async {
    if saved.isEmpty, !released {
      await withCheckedContinuation { gate = $0 }
    }
    saved.append(entry)
  }

  func entries() -> [JournalEntry] {
    saved
  }

  func page(newestFirstFrom offset: Int, limit: Int) -> [JournalEntry] {
    saved.newestFirstPage(from: offset, limit: limit)
  }

  func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    guard let index = saved.firstIndex(where: { $0.id == id }) else {
      throw .missing
    }

    saved[index] = saved[index].withNote(note)
    return saved[index]
  }

  func delete(_ ids: Set<UUID>) {
    saved.removeAll { ids.contains($0.id) }
  }

  func deleteAll() {
    saved.removeAll()
  }

  func count() -> Int {
    saved.count
  }

  func holding(_ ids: Set<UUID>) -> [JournalEntry] {
    saved.filter { ids.contains($0.id) }.sorted { $0.precedes($1) }
  }

  func dailyCards(drawnIn dates: Range<Date>) -> [JournalEntry] {
    saved.dailyCards(drawnIn: dates)
  }

  /// Lets the first save finish.
  func release() {
    released = true
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
  private var released = false
  private var gate: CheckedContinuation<Void, Never>?
}
