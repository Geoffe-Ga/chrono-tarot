import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// Deletes and the Journal's other state: a load already started cannot
/// bring deleted rows back, a detail is popped with its entry at once (re:
/// #41, PR #189 review), stopping choosing drops its confirmation, and one
/// delete runs at a time.
@MainActor
struct JournalDeleteOrderTests {
  /// A load that began before a delete and answers after it must not bring
  /// the deleted rows back.
  @Test
  func `a load started before a delete cannot bring the deleted rows back`() async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: entries)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld {
        await Task.yield()
      }
      model.delete(entries[2])
      await model.completeWrite()
      await store.release()
    }
    #expect(model.entries == [entries[1], entries[0]])
  }

  /// The PR #189 review: deleting from an entry's own detail pops it at
  /// once, even when the reload after it cannot read the journal.
  @Test
  func `deleting from detail pops it at once, whatever the reload finds`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(entries[1])
    model.requestDelete(entries[1].id)
    #expect(model.confirmation == .entry(entries[1].id))
    #expect(model.confirmation?.question == JournalCopy.confirmDeleteSelected.counting(1))
    await store.failNextRead()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(model.path.isEmpty, "the detail goes with its entry")
    #expect(model.loadFailed, "the reload after the delete failed, and the detail was popped anyway")
    #expect(model.entries == [entries[0]])
  }

  @Test
  func `stopping choosing drops a selection confirmation`() async throws {
    let entries = JournalModels.entries(2)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.beginSelecting()
    model.toggle(entries[0].id)
    model.requestDeleteSelected()
    model.endSelecting()
    #expect(model.confirmation == nil)
    model.requestDelete(entries[0].id)
    model.endSelecting()
    #expect(model.confirmation == .entry(entries[0].id), "a detail's confirmation is not choosing's")
  }

  /// One write at a time: a second asked for while one waits is dropped, and
  /// completing twice runs it once.
  @Test
  func `one delete runs at a time`() async throws {
    let entries = JournalModels.entries(3)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.delete(entries[0])
    model.delete(entries[1])
    #expect(model.write == .delete([entries[0].id]))
    #expect(model.writeNumber == 1)
    await model.completeWrite()
    await model.completeWrite()
    #expect(await store.entries() == [entries[1], entries[2]])
  }
}
