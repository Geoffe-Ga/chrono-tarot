import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// Select All in the Journal (FR-JRN-6, re: #279): it chooses what the journal
/// holds as the store answers, however few pages are loaded, and never an entry
/// saved afterwards; what the wearer does meanwhile wins over a late answer.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct JournalSelectAllTests {
  // MARK: Internal

  /// What a wearer can do while Select All is being read.
  enum Meanwhile: CaseIterable {
    case done
    case doneAndSelect
    case tapsARow
  }

  @Test(arguments: [120, 5000])
  func `select all chooses every entry, pages not loaded included, and deletes them all at once`(
    count: Int,
  ) async throws {
    let entries = JournalModels.entries(count)
    let (model, store) = try await Self.choosing(entries)
    #expect(!model.isAllChosen)
    model.changeAll()
    await model.completeWrite()
    #expect(model.entries.count == 50, "no page was loaded for it")
    #expect(model.selection == Set(entries.map(\.id)))
    #expect(model.isAllChosen)
    #expect(await store.pageReads == 1, "nor the list read again")
    model.requestDeleteSelected()
    #expect(model.confirmation?.question == JournalCopy.confirmDeleteSelected.counting(count))
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(await store.entries().isEmpty)
    #expect(await store.deletes.count == 1)
    #expect(model.entries.isEmpty)
    #expect(!model.isSelecting)
  }

  @Test
  func `an entry saved after Select All is neither chosen nor deleted`() async throws {
    let entries = JournalModels.entries(60)
    let (model, store) = try await Self.choosing(entries)
    model.changeAll()
    await model.completeWrite()
    let later = JournalModels.newer(1)
    await store.append(later)
    await model.load()
    #expect(model.entries.first == later)
    #expect(model.selection.count == 60)
    #expect(!model.isSelected(later.id))
    #expect(!model.isAllChosen, "the button offers Select All again")
    model.requestDeleteSelected()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(await store.entries() == [later])
    #expect(model.entries == [later])
  }

  /// Every entry can be chosen by hand too, where all are loaded.
  @Test
  func `the button unchooses all once all are chosen, and goes on choosing`() async throws {
    let entries = JournalModels.entries(2)
    let (model, store) = try await Self.choosing(entries)
    model.toggle(entries[0].id)
    #expect(!model.isAllChosen)
    model.toggle(entries[1].id)
    #expect(model.isAllChosen)
    model.changeAll()
    #expect(model.selection.isEmpty)
    #expect(model.isSelecting)
    #expect(!model.isAllChosen)
    #expect(await store.idReads == 0, "the store is not asked to unchoose")
  }

  @Test
  func `the rows loaded, all chosen by hand, are not all while older ones remain`() async throws {
    let (model, _) = try await Self.choosing(JournalModels.entries(60))
    for entry in model.entries {
      model.toggle(entry.id)
    }
    #expect(model.selection.count == 50)
    #expect(!model.isAllChosen)
  }

  @Test
  func `tapping one row after Select All unchooses that one alone`() async throws {
    let entries = JournalModels.entries(60)
    let (model, _) = try await Self.choosing(entries)
    model.changeAll()
    await model.completeWrite()
    model.toggle(entries[59].id)
    #expect(model.selection == Set(entries.dropLast().map(\.id)))
    #expect(!model.isAllChosen)
    model.toggle(entries[59].id)
    #expect(model.isAllChosen)
  }

  @Test(arguments: Meanwhile.allCases)
  func `what the wearer does while it is read wins over the answer`(meanwhile: Meanwhile) async throws {
    let entries = JournalModels.entries(60)
    let (model, store) = try await Self.choosing(entries)
    try await Self.whileReading(model, store) {
      switch meanwhile {
      case .done:
        model.endSelecting()

      case .doneAndSelect:
        model.endSelecting()
        model.beginSelecting()

      case .tapsARow:
        model.toggle(entries[59].id)
      }
    }
    #expect(model.selection == (meanwhile == .tapsARow ? [entries[59].id] : []))
    #expect(model.isSelecting == (meanwhile != .done))
    #expect(model.write == nil)
  }

  /// Leaving the page cancels the view's task.
  @Test
  func `an answer after the wearer left chooses nothing`() async throws {
    let (model, store) = try await Self.choosing(JournalModels.entries(60))
    await store.holdNextIDs()
    model.changeAll()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      try await waitUntil("the journal holds the read") { await store.isIDsHeld }
      group.cancelAll()
    }
    #expect(model.selection.isEmpty)
    #expect(model.write == nil)
    #expect(model.canChangeAll, "and it can be asked for again")
  }

  @Test
  func `no delete or second Select All can be asked for while it is read`() async throws {
    let entries = JournalModels.entries(60)
    let (model, store) = try await Self.choosing(entries)
    model.toggle(entries[0].id)
    try await Self.whileReading(model, store) {
      #expect(!model.canChangeAll)
      #expect(!model.canDeleteSelected)
      #expect(!model.canDeleteAll)
      model.changeAll()
    }
    #expect(await store.idReads == 1)
    #expect(model.selection.count == 60)
  }

  @Test
  func `select all does nothing unless choosing`() async throws {
    let (model, store) = try await Self.choosing(JournalModels.entries(2))
    model.endSelecting()
    model.changeAll()
    await model.completeWrite()
    #expect(model.selection.isEmpty)
    #expect(await store.idReads == 0)
  }

  // MARK: Failure (FR-JRN-9)

  @Test
  func `a read that fails is told, keeps the choice, and is forgotten after Done`() async throws {
    let record = NoteEditorRecord()
    let entries = JournalModels.entries(60)
    let (model, store) = try await Self.choosing(entries) { record.record($0) }
    model.toggle(entries[59].id)
    await store.failNextIDs()
    model.changeAll()
    await model.completeWrite()
    #expect(model.selection == [entries[59].id])
    #expect(model.failurePlaceAtTop == .control(.selectAll))
    #expect(model.failureLine(at: .control(.selectAll)) == .selectAllFailed)
    #expect(model.failureToReveal == .control(.selectAll))
    #expect(model.writeFailures == 1, "the failure haptic plays")
    #expect(record.posted == [.selectAllFailed])
    #expect(!model.deleteFailed(for: entries[59].id), "no entry failed to be deleted")
    #expect(await store.pageReads == 1, "nothing was deleted, so nothing is read again")
    model.endSelecting()
    model.beginSelecting()
    #expect(model.writeFailureCopy == nil)
  }

  @Test
  func `a read that fails after Done is not told, since nothing waits for it`() async throws {
    let (model, store) = try await Self.choosing(JournalModels.entries(60))
    try await Self.whileReading(model, store, failing: true) { model.endSelecting() }
    #expect(model.writeFailureCopy == nil)
    #expect(model.writeFailures == 0)
  }

  // MARK: Private

  /// A model over a gated store holding `entries`, one page loaded, choosing.
  private static func choosing(
    _ entries: [JournalEntry],
    announce: @escaping @MainActor (JournalAnnouncement) -> Void = { _ in
      // Nobody is listening.
    },
  ) async throws -> (JournalModel, GatedReadJournalStore) {
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModel(
      store: store,
      decks: JournalModels.library(),
      calendar: JournalModels.london(),
      announce: announce,
    )
    await model.load()
    model.beginSelecting()
    return (model, store)
  }

  /// Asks for all, does `act` while the store reads, and lets it answer, or
  /// fail if `failing`.
  private static func whileReading(
    _ model: JournalModel,
    _ store: GatedReadJournalStore,
    failing: Bool = false,
    _ act: () -> Void,
  ) async throws {
    await store.holdNextIDs(failing: failing)
    model.changeAll()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.completeWrite() }
      try await waitUntil("the journal holds the read") { await store.isIDsHeld }
      act()
      await store.releaseIDs()
    }
  }
}
