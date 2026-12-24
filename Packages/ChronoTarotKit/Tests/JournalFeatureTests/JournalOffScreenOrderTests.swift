import Journal
import Testing
@testable import JournalFeature

/// The refresh of the newest page the Journal makes off screen (re: #182)
/// keeps the order of the Journal's other reads and writes (re: #227): the
/// newest read wins, no deleted row comes back, and no page skips an entry.
@MainActor
struct JournalOffScreenOrderTests {
  /// The order #227 fixed holds here too: a refresh that began before a
  /// delete and answers after it brings nothing back.
  @Test(.timeLimit(.minutes(1)))
  func `a refresh started before a delete cannot bring the deleted row back`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let deleted = model.entries[0]
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadNewest() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      model.delete(deleted)
      await model.completeWrite()
      await store.release()
    }
    #expect(!model.entries.contains(deleted))
    while model.hasMore {
      await model.loadMore()
    }
    #expect(model.entries == JournalModels.newestFirst(saved.filter { $0.id != deleted.id }))
  }

  /// Swiping away while the reload after a delete still reads overtakes it.
  /// The rows deleted are out of the list already, so the refresh in its
  /// place leaves the next page where it should start.
  @Test(.timeLimit(.minutes(1)))
  func `a refresh that overtakes the reload after a delete skips no entry`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let deleted = [model.entries[10], model.entries[80]]
    model.beginSelecting()
    deleted.forEach { model.toggle($0.id) }
    model.requestDeleteSelected()
    try model.confirm(#require(model.confirmation))
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await model.loadNewest()
      await store.release()
    }
    let left = JournalModels.newestFirst(saved.filter { !deleted.contains($0) })
    #expect(model.entries == Array(left.prefix(98)))
    while model.hasMore {
      await model.loadMore()
    }
    #expect(model.entries == left)
  }

  /// Coming back on screen starts a full reload, which a refresh still
  /// being read must not replace.
  @Test(.timeLimit(.minutes(1)))
  func `a refresh that a reload on screen overtook changes nothing`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let drawn = JournalModels.newer(1)
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadNewest() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await store.append(drawn)
      await model.load()
      await store.release()
    }
    #expect(model.entries.first == drawn)
    #expect(model.entries.count == 100)
  }

  /// A page asked for while a refresh runs is read once it has finished,
  /// as after a reload.
  @Test(.timeLimit(.minutes(1)))
  func `a page asked for during a refresh is read after it`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadNewest() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await model.loadMore()
      await store.release()
    }
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(100)))
  }
}
