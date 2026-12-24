import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// The Journal loads in pages (FR-JRN-2): one page at first, the next as
/// the wearer nears the end of what is loaded, and a reload keeps what the
/// wearer has scrolled into.
@MainActor
struct JournalPagingTests {
  @Test
  func `the first load reads one page of the newest entries, and says there are more`() async throws {
    let saved = JournalModels.entries(120)
    let model = try await JournalModels.model(JournalModels.store(holding: saved))
    #expect(!model.hasMore, "nothing is known to remain before the first load")

    await model.load()

    #expect(JournalModel.pageSize == 50)
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(50)))
    #expect(model.hasMore)
  }

  @Test
  func `each page loaded is added after the last, until a short page says nothing remains`() async throws {
    let saved = JournalModels.entries(120)
    let model = try await JournalModels.model(JournalModels.store(holding: saved))
    await model.load()

    await model.loadMore()
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(100)))
    #expect(model.hasMore)

    await model.loadMore()
    #expect(model.entries == JournalModels.newestFirst(saved))
    #expect(!model.hasMore)
  }

  @Test
  func `loading more when nothing remains reads nothing`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(3))
    let model = try JournalModels.model(store)
    await model.load()
    #expect(!model.hasMore)
    #expect(await store.pageReads == 1)

    await model.loadMore()

    #expect(await store.pageReads == 1)
    #expect(model.entries.count == 3)
  }

  @Test
  func `a page of exactly the page size leaves one more read, which finds nothing`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(50)))
    await model.load()
    #expect(model.hasMore)
    await model.loadMore()
    #expect(model.entries.count == 50)
    #expect(!model.hasMore)
  }

  /// A reload after a save shows the new draw at the top and keeps every
  /// page the wearer had scrolled into.
  @Test
  func `a reload reads as many entries as are loaded, from the newest, so a new draw tops the list`() async throws {
    let saved = JournalModels.entries(120)
    let store = try await JournalModels.store(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await model.loadMore()
    let drawn = JournalEntry.fixture(id: SequentialIDs.id(500), drawnAt: Date(timeIntervalSince1970: 1_900_000_000))
    try await store.append(drawn)

    await model.load()

    #expect(model.entries.count == 100)
    #expect(model.entries.first == drawn)
    #expect(Array(model.entries.dropFirst()) == Array(JournalModels.newestFirst(saved).prefix(99)))
    #expect(model.hasMore)
  }

  /// A save between two pages shifts every older entry down by one, so the
  /// next page starts with an entry already shown. It is shown once.
  @Test
  func `a draw saved between two pages never shows an entry twice`() async throws {
    let store = try await JournalModels.store(holding: JournalModels.entries(60))
    let model = try JournalModels.model(store)
    await model.load()
    try await store.append(JournalEntry.fixture(
      id: SequentialIDs.id(500),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
    ))

    await model.loadMore()

    #expect(model.entries.count == 60)
    #expect(Set(model.entries.map(\.id)).count == model.entries.count)
    #expect(model.entries == JournalModels.newestFirst(JournalModels.entries(60)))
  }

  /// A page asked for while a load is running is not read beside it, nor
  /// lost when the load ends: it is read once the load has finished.
  @Test(.timeLimit(.minutes(1)))
  func `a page asked for while a load is running is read once the load finishes`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    let last = try #require(model.entries.last)
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      model.rowAppeared(last)
      await model.loadRequestedPage()
      #expect(await store.pageReads == 2, "the page was not asked for while the load ran")
      await store.release()
    }
    #expect(await store.pageReads == 3)
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(100)))
  }

  /// A page asked for while that same page is being read is not read again
  /// once it lands: it is no longer the next page.
  @Test(.timeLimit(.minutes(1)))
  func `a page asked for while it is being read is read once`() async throws {
    let saved = JournalModels.entries(200)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadMore() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await model.loadMore()
      await store.release()
    }
    #expect(await store.pageReads == 2)
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(100)))
  }

  @Test(.timeLimit(.minutes(1)))
  func `a page that a newer load overtook adds nothing`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadMore() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await model.load()
      await store.release()
    }
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(50)), "the late page must not be added")
  }

  @Test(.timeLimit(.minutes(1)))
  func `a page whose task was cancelled adds nothing`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await store.holdNextRead(answering: saved)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadMore() }
      while await !store.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      group.cancelAll()
      await store.release()
    }
    #expect(model.entries.count == 50)
    #expect(model.hasMore)
  }

  /// ARCH-9: a page that cannot be read is reported at the end of the
  /// list, the entries already shown stay, and the next of the last rows to
  /// appear asks for the page again, which clears the failure when it reads.
  @Test
  func `a page that cannot be read is reported, keeps the entries shown, and is asked for again`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    await model.load()
    let last = try #require(model.entries.last)
    await store.failNextRead()
    model.rowAppeared(last)
    #expect(model.pageRequest == 50)

    await model.loadRequestedPage()

    #expect(model.pageFailed)
    #expect(!model.loadFailed, "the journal opened; only the older page failed")
    #expect(model.entries.count == 50)
    #expect(model.hasMore)
    #expect(model.pageRequest == nil, "a failed page is no longer asked for, so asking again is a change")
    model.rowAppeared(last)
    #expect(model.pageRequest == 50)
    await model.loadRequestedPage()
    #expect(!model.pageFailed)
    #expect(model.entries.count == 100)
  }

  @Test
  func `a reload that works clears a page's failure`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextRead()
    await model.loadMore()
    #expect(model.pageFailed)

    await model.load()

    #expect(!model.pageFailed)
  }

  @Test
  func `a reload that cannot read keeps the entries shown`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(10))
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextRead()

    await model.load()

    #expect(model.loadFailed)
    #expect(model.entries.count == 10)
  }
}
