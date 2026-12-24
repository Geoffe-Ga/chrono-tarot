import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// What the Journal says when its store could not be opened (NFR-9): that
/// the journal couldn't be opened and hasn't been changed, and not that it
/// could not be read, which is a store that opened and then failed a read.
/// `JournalCopyTests` pins each line's English in the catalog.
@MainActor
struct JournalUnopenableTests {
  @Test
  func `a journal that could not be opened says so, and that it has not been changed`() async throws {
    let model = try JournalModels.model(UnavailableJournalStore())
    await model.load()
    #expect(model.loadFailed)
    #expect(model.isUnopenable)
    #expect(model.loadFailureCopy == .unopenable)
    #expect(model.entries.isEmpty)
    #expect(!model.canSelect, "there is nothing to choose, and so nothing to delete")
    #expect(!model.canDeleteAll)
    _ = JournalView(model: model).body
  }

  @Test
  func `a journal that opened and could not be read says that instead`() async throws {
    let model = try JournalModels.model(FailingJournalStore())
    await model.load()
    #expect(model.loadFailed)
    #expect(!model.isUnopenable)
    #expect(model.loadFailureCopy == .loadFailed)
  }

  @Test
  func `a journal that loads says nothing failed`() async throws {
    let model = try JournalModels.model(InMemoryJournalStore())
    await model.load()
    #expect(model.loadFailureCopy == nil)
    #expect(!model.isUnopenable)
  }
}
