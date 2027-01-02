import Foundation
import Journal

/// The app's journal, which has the card-of-the-day widget reloaded after
/// each write that may have changed today's card (FR-SYS-4, docs/adr/0033).
///
/// The composition root wraps the one store in it, so every way to draw or
/// delete goes through it, whichever screen or intent asks. Saving a card of
/// the day reloads the widget, and so does any delete, since telling whether
/// today's card was among the deleted would cost a read and a reload asked
/// for by an app in front costs the widget nothing. An ordinary draw and a
/// note change nothing the widget shows, and a write that fails changed
/// nothing.
struct WidgetReloadingJournalStore: JournalStore {
  // MARK: Lifecycle

  /// `inner`, with `reload` called after each such write.
  init(wrapping inner: any JournalStore, reload: @escaping @Sendable () -> Void) {
    self.inner = inner
    self.reload = reload
  }

  // MARK: Internal

  func append(_ entry: JournalEntry) async throws(JournalError) {
    try await inner.append(entry)
    if entry.kind == .daily {
      reload()
    }
  }

  func delete(_ ids: Set<UUID>) async throws(JournalError) {
    try await inner.delete(ids)
    reload()
  }

  func deleteAll() async throws(JournalError) {
    try await inner.deleteAll()
    reload()
  }

  func setNote(_ note: String?, forEntry id: UUID) async throws(JournalError) -> JournalEntry {
    try await inner.setNote(note, forEntry: id)
  }

  func entries() async throws(JournalError) -> [JournalEntry] {
    try await inner.entries()
  }

  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry] {
    try await inner.page(newestFirstFrom: offset, limit: limit)
  }

  func count() async throws(JournalError) -> Int {
    try await inner.count()
  }

  func ids() async throws(JournalError) -> Set<UUID> {
    try await inner.ids()
  }

  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    try await inner.holding(ids)
  }

  func dailyCards(drawnIn dates: Range<Date>) async throws(JournalError) -> [JournalEntry] {
    try await inner.dailyCards(drawnIn: dates)
  }

  // MARK: Private

  private let inner: any JournalStore
  private let reload: @Sendable () -> Void
}
