import Journal
import Testing
@testable import JournalFeature

/// Deletes and the Journal's other state: a load already started cannot
/// bring deleted rows back, a detail is popped with its entry at once (re:
/// #41, PR #189 review), stopping choosing drops its confirmation, and one
/// delete runs at a time, with the next waiting its turn.
@MainActor
struct JournalDeleteOrderTests {
  /// A load that began before a delete and answers after it must not bring
  /// the deleted rows back.
  @Test(.timeLimit(.minutes(1)))
  func `a load started before a delete cannot bring the deleted rows back`() async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: entries)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld, !Task.isCancelled {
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

  /// One write at a time: a delete asked for while another waits, by swipe
  /// or from detail, runs after it and is never dropped (re: #199). It
  /// starts no task of its own, which would cancel the one running, and the
  /// same delete asked for twice runs once.
  @Test
  func `a delete asked for while one waits runs after it`() async throws {
    let entries = JournalModels.entries(4)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(entries[2])
    model.delete(entries[0])
    model.delete(entries[1])
    model.requestDelete(entries[2].id)
    try model.confirm(#require(model.confirmation))
    model.delete(entries[0])
    model.delete(entries[1])
    #expect(model.write == .delete([entries[0].id]))
    #expect(model.writeNumber == 1)
    await model.completeWrite()
    #expect(await store.entries() == [entries[3]])
    #expect(await store.deletes == [[entries[0].id], [entries[1].id], [entries[2].id]])
    #expect(model.entries == [entries[3]])
    #expect(model.path.isEmpty)
    #expect(model.write == nil)
    await model.completeWrite()
    #expect(await store.deletes.count == 3, "completing again runs nothing")
  }

  /// A delete asked for while the reload after another still runs is not
  /// lost either (re: #199).
  @Test(.timeLimit(.minutes(1)))
  func `a delete asked for during another's reload runs after it`() async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: [entries[1], entries[2]])
    model.delete(entries[0])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      model.delete(entries[1])
      await store.release()
    }
    #expect(await store.entries() == [entries[2]])
    #expect(model.entries == [entries[2]])
    #expect(model.write == nil)
  }

  /// A delete that works after one that failed does not hide the failure:
  /// the line stays, and names every entry that was not deleted.
  @Test
  func `a delete that works does not hide the failure of one before it`() async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextWrite()
    model.delete(entries[0])
    model.delete(entries[1])
    await model.completeWrite()
    #expect(await store.entries() == [entries[0], entries[2]])
    #expect(model.entries == [entries[2], entries[0]])
    #expect(model.writeFailureCopy == .deleteFailed)
    #expect(model.deleteFailed(for: entries[0].id))
    #expect(!model.deleteFailed(for: entries[1].id))
    #expect(model.writeFailures == 1)
    await model.load()
    #expect(model.writeFailureCopy == nil, "a later load that works clears it, as before")
  }

  /// A delete that failed is over, so asking for it again while the reload
  /// after an earlier delete still runs is a retry, not a repeat: it runs,
  /// and once it has worked its failure is no longer reported.
  @Test(.timeLimit(.minutes(1)))
  func `a failed delete asked for again during the reload runs again`() async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: [entries[1], entries[2]])
    await store.failWrite(after: 1)
    model.delete(entries[0])
    model.delete(entries[1])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      #expect(model.deleteFailed(for: entries[1].id))
      model.delete(entries[1])
      model.delete(entries[1])
      await store.release()
    }
    #expect(await store.deletes == [[entries[0].id], [entries[1].id]], "the retry runs, once")
    #expect(model.entries == [entries[2]])
    #expect(model.writeFailures == 1)
    #expect(model.writeFailureCopy == nil, "the entry that failed is deleted now")
  }

  /// A delete asked for again while the store is still deleting it is a
  /// repeat, and runs once.
  @Test(.timeLimit(.minutes(1)))
  func `a delete asked for again while it runs runs once`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextDelete()
    model.delete(entries[0])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      model.delete(entries[0])
      await store.release()
    }
    #expect(await store.deletes == [[entries[0].id]])
    #expect(model.entries == [entries[1]])
  }

  /// Delete All is disabled for as long as a write or its reload runs, so a
  /// tap on it is never taken and then dropped.
  @Test(.timeLimit(.minutes(1)))
  func `delete all is disabled until another delete's reload ends`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: [entries[1]])
    model.delete(entries[0])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      #expect(!model.canDeleteAll)
      await store.release()
    }
    #expect(model.canDeleteAll)
  }

  @Test
  func `two deletes that fail are both reported`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextWrite(2)
    model.delete(entries[0])
    model.delete(entries[1])
    await model.completeWrite()
    #expect(model.deleteFailed(for: entries[0].id))
    #expect(model.deleteFailed(for: entries[1].id))
    #expect(model.writeFailures == 2)
  }
}
