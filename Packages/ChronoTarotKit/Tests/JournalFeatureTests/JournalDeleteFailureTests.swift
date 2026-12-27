import Journal
import Testing
@testable import JournalFeature

/// What a failed write tells the wearer (FR-JRN-9, ARCH-9): the line names
/// the write that failed, a count read before Delete All or a delete, and a
/// delete asked from an entry's detail is reported in that detail, which
/// stays shown.
@MainActor
struct JournalDeleteFailureTests {
  @Test
  func `a failed count says the entries could not be counted, not deleted`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(2))
    let model = try JournalModels.model(store)
    await model.load()
    #expect(model.writeFailureCopy == nil)
    await store.failNextWrite()
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(model.writeFailureCopy == .countFailed)
    _ = JournalView(model: model).body
  }

  @Test
  func `a failed delete says the entries could not be deleted, until a write works`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await store.failNextWrite()
    model.delete(entries[0])
    await model.completeWrite()
    #expect(model.writeFailureCopy == .deleteFailed)
    model.delete(entries[0])
    await model.completeWrite()
    #expect(model.writeFailureCopy == nil)
  }

  @Test
  func `a delete from detail that fails is reported in that detail, which stays shown`() async throws {
    let entries = JournalModels.entries(2)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(entries[0])
    let view = JournalView(model: model)
    #expect(try #require(view.detailView(for: .entry(entries[0].id))).failure == nil)
    await store.failNextWrite()
    model.requestDelete(entries[0].id)
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(model.path == [.entry(entries[0].id)], "the entry was not deleted, so its detail stays")
    let detail = try #require(view.detailView(for: .entry(entries[0].id)))
    #expect(detail.failure == .deleteFailed)
    _ = detail.body
    #expect(
      try #require(view.detailView(for: .entry(entries[1].id))).failure == nil,
      "another entry's detail did not fail",
    )
  }
}
