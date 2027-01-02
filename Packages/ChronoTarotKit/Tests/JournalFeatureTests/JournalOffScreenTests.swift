import Testing
@testable import Journal
@testable import JournalFeature

/// While another page is on screen, a change of page or a save reads only
/// the newest page of the journal, and keeps the older entries loaded as
/// they are (re: #182): the wearer comes back to the same list, with a draw
/// saved meanwhile already at the top.
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct JournalOffScreenTests {
  /// Counted by the store itself: one read of one page's rows each time,
  /// however many entries are loaded, where a reload on screen maps them all.
  @Test
  func `off screen, each refresh maps one page of rows, and a reload on screen maps every row loaded`() async throws {
    let saved = JournalModels.entries(200)
    let store = try SwiftDataJournalStore.inMemory()
    for entry in saved {
      try await store.append(entry)
    }
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(4, of: model)
    var before = await store.rowsMapped

    for _ in 1 ... 4 {
      await model.loadNewest()
    }

    #expect(await store.rowsMapped - before == 4 * JournalModel.pageSize)
    #expect(model.entries == JournalModels.newestFirst(saved), "the wearer's place is kept")
    before = await store.rowsMapped
    await model.load()
    #expect(await store.rowsMapped - before == 200)
  }

  @Test
  func `off screen, a refresh is one read of the journal, with no full read and no check`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    await model.loadNewest()
    #expect(await store.pageReads == 3, "two pages, then the refresh")
    #expect(await store.fullReads == 0)
    #expect(await store.holdingReads == 0, "no detail is open")
  }

  /// The list is grouped by day again only when an entry changed.
  @Test
  func `a refresh that finds nothing new leaves the list alone`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let before = model.groupings
    await model.loadNewest()
    #expect(model.groupings == before)
    await store.append(JournalModels.newer(1))
    await model.loadNewest()
    #expect(model.groupings == before + 1)
  }

  /// A draw saved behind the Journal is there before it is next shown, the
  /// older entries stay, and the pages after them skip and repeat nothing.
  @Test
  func `a draw saved off screen tops the list, and the next page follows on`() async throws {
    let saved = JournalModels.entries(120)
    let store = try await JournalModels.store(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let drawn = JournalModels.newer(1)
    try await store.append(drawn)

    await model.loadNewest()

    let newest = JournalModels.newestFirst(saved + [drawn])
    #expect(model.entries == Array(newest.prefix(101)))
    #expect(model.days.flatMap(\.entries) == model.entries)
    #expect(model.hasMore)
    await model.loadMore()
    #expect(model.entries == newest)
    #expect(!model.hasMore)
  }

  @Test
  func `a refresh of a journal loaded to its end still has nothing more`() async throws {
    let saved = JournalModels.entries(60)
    let model = try await JournalModels.model(JournalModels.store(holding: saved))
    try await JournalModels.loadPages(2, of: model)
    #expect(!model.hasMore)
    await model.loadNewest()
    #expect(model.entries == JournalModels.newestFirst(saved))
    #expect(!model.hasMore)
  }

  /// Launch opens on Draw, so the Journal's first read is off screen.
  @Test
  func `the first refresh loads the newest page, and says there are more`() async throws {
    let saved = JournalModels.entries(120)
    let model = try await JournalModels.model(JournalModels.store(holding: saved))
    await model.loadNewest()
    #expect(model.entries == Array(JournalModels.newestFirst(saved).prefix(50)))
    #expect(model.hasMore)
  }

  /// The older entries are kept only while the page read reaches them. After
  /// a page or more of new draws there may be entries between the two that
  /// were never read, so the older ones go, and load again as pages.
  @Test(arguments: [(49, 109), (50, 50), (70, 50)])
  func `a refresh never leaves a gap between the newest page and the older entries`(
    drawn: Int,
    listed: Int,
  ) async throws {
    let saved = JournalModels.entries(60)
    let store = try await JournalModels.store(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let draws = (1 ... drawn).map(JournalModels.newer)
    for draw in draws {
      try await store.append(draw)
    }

    await model.loadNewest()

    let newest = JournalModels.newestFirst(saved + draws)
    #expect(model.entries == Array(newest.prefix(listed)))
    try await JournalModels.loadRemainingPages(of: model)
    #expect(model.entries == newest)
  }

  /// The oldest entry, which nothing in the short page read comes after.
  @Test
  func `an entry gone from a journal of less than a page goes from the list`() async throws {
    let saved = JournalModels.entries(50)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    await store.remove(saved[0].id)
    await model.loadNewest()
    #expect(model.entries == JournalModels.newestFirst(Array(saved.dropFirst())))
    #expect(!model.hasMore)
  }

  @Test
  func `a refresh that cannot read says so and keeps the entries shown`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    await store.failNextRead()
    await model.loadNewest()
    #expect(model.loadFailed)
    #expect(model.entries.count == 100)
    await model.loadNewest()
    #expect(!model.loadFailed)
  }
}
