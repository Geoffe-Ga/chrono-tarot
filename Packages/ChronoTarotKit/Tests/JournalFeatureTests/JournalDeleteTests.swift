import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// Deleting in the Journal: by swipe with no confirmation (FR-JRN-5), by
/// selection after a confirmation stating the count (FR-JRN-6), all after
/// one stating the count of the whole journal (FR-JRN-7), and from detail,
/// which pops at once (re: #41, PR #189 review). Rows leave only once the
/// store has deleted them, and a failure is reported (ARCH-9).
@MainActor
struct JournalDeleteTests {
  @Test
  func `a swipe deletes its entry with no confirmation, and the rest keep their order`() async throws {
    let entries = JournalModels.entries(3)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.delete(entries[1])
    #expect(model.confirmation == nil)
    #expect(model.write == .delete([entries[1].id]))
    await model.completeWrite()
    #expect(await store.entries() == [entries[0], entries[2]])
    #expect(model.entries == [entries[2], entries[0]])
    #expect(model.write == nil)
  }

  /// Draw reads today's card again when told (re: #242), so it is told of
  /// each delete the store did, and of nothing else.
  @Test
  func `each delete that works is told to the other areas, and no count or failure is`() async throws {
    let entries = JournalModels.entries(4)
    let store = await JournalModels.gated(holding: entries)
    var deletes = 0
    let model = try JournalModel(
      store: store,
      decks: JournalModels.library(),
      calendar: JournalModels.london(),
      onDeleted: { deletes += 1 },
    )
    await model.load()
    await store.failNextWrite()
    model.delete(entries[0])
    await model.completeWrite()
    #expect(deletes == 0, "the store kept the entry")
    model.delete(entries[0])
    await model.completeWrite()
    #expect(deletes == 1)
    model.confirm(.selected([entries[1].id, entries[2].id]))
    await model.completeWrite()
    #expect(deletes == 2)
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(deletes == 2, "a count deletes nothing")
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(deletes == 3)
    #expect(await store.entries().isEmpty)
  }

  @Test
  func `choosing three and confirming deletes exactly those, then stops choosing`() async throws {
    let entries = JournalModels.entries(5)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.beginSelecting()
    #expect(model.isSelecting)
    #expect(model.selection.isEmpty)
    #expect(!model.canDeleteSelected, "nothing is chosen yet")
    let chosen = Set([entries[0].id, entries[2].id, entries[4].id])
    for id in chosen {
      model.toggle(id)
    }
    #expect(model.isSelected(entries[0].id))
    #expect(!model.isSelected(entries[1].id))
    model.requestDeleteSelected()
    #expect(model.confirmation == .selected(chosen))
    #expect(model.confirmation?.question == JournalCopy.confirmDeleteSelected.counting(3))
    #expect(await store.entries().count == 5, "nothing is deleted before the wearer confirms")
    try model.confirm(#require(model.confirmation))
    #expect(model.confirmation == nil)
    await model.completeWrite()
    #expect(await store.entries() == [entries[1], entries[3]])
    #expect(model.entries == [entries[3], entries[1]])
    #expect(!model.isSelecting, "choosing ends with the delete")
    #expect(model.selection.isEmpty)
  }

  /// Cancelling deletes nothing and returns to where the wearer was:
  /// still choosing, with the same choice.
  @Test
  func `cancelling a confirmation deletes nothing and keeps the choice`() async throws {
    let entries = JournalModels.entries(3)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.beginSelecting()
    model.toggle(entries[0].id)
    model.toggle(entries[1].id)
    model.toggle(entries[1].id)
    #expect(model.selection == [entries[0].id], "a second toggle unchooses")
    model.requestDeleteSelected()
    model.cancel()
    #expect(model.confirmation == nil)
    #expect(model.selection == [entries[0].id])
    #expect(model.write == nil)
    #expect(await store.entries() == entries)
  }

  @Test
  func `delete selected is refused with nothing chosen, and choosing needs an entry`() async throws {
    let empty = try JournalModels.model(InMemoryJournalStore())
    await empty.load()
    empty.beginSelecting()
    #expect(!empty.isSelecting, "an empty Journal has nothing to choose")
    let store = try await JournalModels.store(holding: JournalModels.entries(2))
    let model = try JournalModels.model(store)
    await model.load()
    model.toggle(SequentialIDs.id(1))
    #expect(model.selection.isEmpty, "a toggle while not choosing does nothing")
    model.requestDeleteSelected()
    #expect(model.confirmation == nil)
    model.beginSelecting()
    model.requestDeleteSelected()
    #expect(model.confirmation == nil, "nothing chosen, so nothing to confirm")
    model.endSelecting()
    #expect(!model.isSelecting)
  }

  /// FR-JRN-7: the count is the journal's, not the page loaded.
  @Test
  func `delete all states the whole journal's count, and confirming empties it`() async throws {
    let entries = JournalModels.entries(120)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    #expect(model.entries.count == 50, "one page is loaded")
    model.beginSelecting()
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(model.confirmation == .all(count: 120))
    #expect(model.confirmation?.question == JournalCopy.confirmDeleteAll.counting(120))
    #expect(await store.entries().count == 120)
    model.cancel()
    #expect(await store.entries().count == 120, "cancelling deletes nothing")
    #expect(model.isSelecting, "and leaves the wearer choosing")
    model.requestDeleteAll()
    await model.completeWrite()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(await store.entries().isEmpty)
    #expect(model.entries.isEmpty)
    #expect(model.days.isEmpty)
    #expect(!model.isSelecting)
    #expect(!model.canSelect, "an empty Journal offers no selection")
    #expect(!model.canDeleteAll)
  }

  @Test
  func `delete all is unavailable with no entries`() async throws {
    let model = try JournalModels.model(InMemoryJournalStore())
    await model.load()
    model.requestDeleteAll()
    #expect(model.write == nil)
  }

  /// A failed delete leaves every row, says so, and the next delete or load
  /// that works clears it.
  @Test
  func `a failed delete keeps every row and says so until a write or load works`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextWrite()
    model.delete(entries[0])
    await model.completeWrite()
    #expect(model.deleteFailure == .unavailable)
    #expect(model.entries == JournalModels.newestFirst(entries))
    #expect(await store.entries() == entries)
    model.delete(entries[0])
    await model.completeWrite()
    #expect(model.deleteFailure == nil)
    #expect(model.entries == [entries[1]])
    model.beginSelecting()
    model.requestDeleteAll()
    await model.completeWrite()
    await store.failNextWrite()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(model.deleteFailure == .unavailable)
    #expect(model.entries == [entries[1]])
    #expect(model.isSelecting, "a failed delete keeps the wearer choosing")
    await model.load()
    #expect(model.deleteFailure == nil, "a load that works clears it")
  }

  @Test
  func `a count that fails is reported and asks nothing`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(2))
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextWrite()
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(model.deleteFailure == .unavailable)
    #expect(model.confirmation == nil)
    #expect(model.entries.count == 2)
  }
}
