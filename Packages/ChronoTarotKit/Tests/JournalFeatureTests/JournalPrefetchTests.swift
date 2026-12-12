import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// The next page is asked for when one of the last rows loaded appears, and
/// never twice for one page (FR-JRN-2, ARCH-12): the view reports rows, and
/// the model decides.
@MainActor
struct JournalPrefetchTests {
  @Test
  func `a row among the last ten loaded asks for the next page, and an earlier row does not`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(120)))
    await model.load()
    #expect(JournalModel.prefetchCount == 10)

    model.rowAppeared(model.entries[39])
    #expect(model.pageRequest == nil)

    model.rowAppeared(model.entries[40])
    #expect(model.pageRequest == 50)
  }

  @Test
  func `the requested page is loaded once, however many rows ask for it`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    await model.load()
    model.rowAppeared(model.entries[45])
    model.rowAppeared(model.entries[49])
    #expect(model.pageRequest == 50)

    await model.loadRequestedPage()
    await model.loadRequestedPage()

    #expect(model.entries.count == 100)
    #expect(await store.pageReads == 2, "one read for the first load and one for the page")
  }

  @Test
  func `with no page requested, nothing is loaded`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    await model.load()

    await model.loadRequestedPage()

    #expect(model.entries.count == 50)
    #expect(await store.pageReads == 1)
  }

  @Test
  func `after a page lands, only the new last rows ask for the next one`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(120)))
    await model.load()
    model.rowAppeared(model.entries[40])
    await model.loadRequestedPage()

    model.rowAppeared(model.entries[40])
    #expect(model.pageRequest == 50, "a row of an earlier page asks for nothing new")

    model.rowAppeared(model.entries[95])
    #expect(model.pageRequest == 100)
  }

  @Test
  func `when nothing remains, the last row asks for nothing`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(5)))
    await model.load()
    model.rowAppeared(model.entries[4])
    #expect(model.pageRequest == nil)
  }

  @Test
  func `a row that is not loaded asks for nothing`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(60)))
    await model.load()
    model.rowAppeared(JournalEntry.fixture(id: SequentialIDs.id(999)))
    #expect(model.pageRequest == nil)
  }

  /// A reload clears the request, so a row that appears after it can ask
  /// again, even for the same page.
  @Test
  func `a reload clears the page request`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(120)))
    await model.load()
    model.rowAppeared(model.entries[45])
    await model.load()
    #expect(model.pageRequest == nil)
  }
}
