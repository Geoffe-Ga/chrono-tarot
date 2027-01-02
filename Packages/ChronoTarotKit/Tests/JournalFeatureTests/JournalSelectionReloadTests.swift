import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// What a reload does to the entries chosen (FR-JRN-6, re: #279): one the
/// journal no longer holds is no longer chosen, so the count stays true, and
/// every other stays chosen, whatever page it is on.
@MainActor
struct JournalSelectionReloadTests {
  // MARK: Internal

  @Test
  func `entries that are gone leave the selection, pages not loaded included`() async throws {
    let (model, store) = try await Self.choosing(60)
    model.changeAll()
    await model.completeWrite()
    await store.remove(Self.entries[59].id)
    await store.remove(Self.entries[0].id)
    await model.load()
    #expect(model.selection == Set(Self.entries[1 ... 58].map(\.id)))
    #expect(model.isAllChosen, "all that is left is chosen")
  }

  @Test
  func `a question already asked counts only what is left, and goes when nothing is`() async throws {
    let (model, store) = try await Self.choosing(3)
    model.toggle(Self.entries[0].id)
    model.toggle(Self.entries[1].id)
    model.requestDeleteSelected()
    await store.remove(Self.entries[0].id)
    await model.load()
    #expect(model.confirmation == .selected([Self.entries[1].id]))
    await store.remove(Self.entries[1].id)
    await model.load()
    #expect(model.confirmation == nil)
    #expect(model.isSelecting, "one entry is left to choose")
  }

  @Test
  func `choosing stops when a reload finds the journal empty`() async throws {
    let (model, store) = try await Self.choosing(1)
    model.toggle(Self.entries[0].id)
    await store.remove(Self.entries[0].id)
    await model.load()
    #expect(!model.isSelecting)
    #expect(model.selection.isEmpty)
  }

  /// Reading every id costs as much as reading the journal, so a reload that
  /// shows each chosen entry does not.
  @Test
  func `a reload asks the store only for chosen entries it did not read`() async throws {
    let (model, store) = try await Self.choosing(60)
    model.toggle(Self.entries[59].id)
    await model.load()
    #expect(await store.idReads == 0)
    #expect(model.selection == [Self.entries[59].id])
  }

  @Test
  func `entries stay chosen if the store cannot say that they are gone`() async throws {
    let (model, store) = try await Self.choosing(60)
    model.changeAll()
    await model.completeWrite()
    await store.failNextIDs()
    await model.load()
    #expect(model.selection.count == 60)
    #expect(model.writeFailureCopy == nil, "the wearer asked for nothing")
  }

  /// Reloads off screen read one page alone.
  @Test
  func `entries chosen on older pages stay chosen when only the newest page is read`() async throws {
    let (model, _) = try await Self.choosing(60)
    await model.loadMore()
    model.toggle(Self.entries[0].id)
    await model.loadNewest()
    #expect(model.selection == [Self.entries[0].id])
  }

  // MARK: Private

  /// Sixty entries, oldest first: a page and ten.
  private static let entries = JournalModels.entries(60)

  /// A model over a gated store holding the first `count` of ``entries``, one
  /// page loaded, choosing.
  private static func choosing(_ count: Int) async throws -> (JournalModel, GatedReadJournalStore) {
    let store = await JournalModels.gated(holding: Array(entries.prefix(count)))
    let model = try JournalModels.model(store)
    await model.load()
    model.beginSelecting()
    return (model, store)
  }
}
