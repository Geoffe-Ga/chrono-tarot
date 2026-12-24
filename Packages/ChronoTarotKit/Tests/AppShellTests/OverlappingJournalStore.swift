import Foundation
import Journal

/// A journal that makes two saves overlap: it holds the first until the test
/// releases it, which a test does once the other draw has ended.
actor OverlappingJournalStore: JournalStore {
  // MARK: Lifecycle

  init(wrapping inner: any JournalStore) {
    self.inner = inner
  }

  // MARK: Internal

  func append(_ entry: JournalEntry) async throws(JournalError) {
    if !released, held == nil {
      await withCheckedContinuation { held = $0 }
    }
    try await inner.append(entry)
  }

  /// Lets the save that is held finish, and holds no other.
  func release() {
    released = true
    held?.resume()
    held = nil
  }

  func entries() async throws(JournalError) -> [JournalEntry] {
    try await inner.entries()
  }

  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry] {
    try await inner.page(newestFirstFrom: offset, limit: limit)
  }

  func setNote(_ note: String?, forEntry id: UUID) async throws(JournalError) -> JournalEntry {
    try await inner.setNote(note, forEntry: id)
  }

  func delete(_ ids: Set<UUID>) async throws(JournalError) {
    try await inner.delete(ids)
  }

  func deleteAll() async throws(JournalError) {
    try await inner.deleteAll()
  }

  func count() async throws(JournalError) -> Int {
    try await inner.count()
  }

  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    try await inner.holding(ids)
  }

  func dailyCards(drawnIn dates: Range<Date>) async throws(JournalError) -> [JournalEntry] {
    try await inner.dailyCards(drawnIn: dates)
  }

  // MARK: Private

  private let inner: any JournalStore
  private var released = false
  private var held: CheckedContinuation<Void, Never>?
}
