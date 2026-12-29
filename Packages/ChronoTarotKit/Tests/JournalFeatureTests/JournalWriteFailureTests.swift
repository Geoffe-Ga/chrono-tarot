import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// Every write the Journal area makes, each against a store that fails it,
/// and what the wearer is told (FR-JRN-9, UX-5): the line on screen, whose
/// English `JournalCopyTests` pins in the catalog, and the failure haptic.
/// No write fails silently, and none takes a row away that the store kept.
///
/// The writes are: a delete by swipe, the selected entries' delete, the
/// count before Delete All and Delete All itself, a delete from an entry's
/// detail, and a note saved or deleted from the Journal's editor. Draw's
/// writes, the draw it saves and the note its editor writes, are tested in
/// DrawFeatureTests and AppShellTests.
@MainActor
struct JournalWriteFailureTests {
  // MARK: Internal

  /// A note write: saving the draft, or deleting the note.
  enum NoteWrite {
    case save
    case delete
  }

  @Test
  func `a swipe delete that fails says so, plays failure, and keeps the row`() async throws {
    let (model, store) = try await Self.loaded()
    await store.failNextWrite()
    model.delete(Self.entries[0])
    await model.completeWrite()
    Self.expectDeleteFailed(model, failures: 1)
  }

  @Test
  func `a delete of the selected entries that fails says so, plays failure, and keeps the rows`() async throws {
    let (model, store) = try await Self.loaded()
    model.beginSelecting()
    model.toggle(Self.entries[0].id)
    model.toggle(Self.entries[1].id)
    model.requestDeleteSelected()
    await store.failNextWrite()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    Self.expectDeleteFailed(model, failures: 1)
    #expect(model.isSelecting, "the wearer is still choosing, so they can try again")
  }

  @Test
  func `a Delete All that fails says so, plays failure, and keeps every row`() async throws {
    let (model, store) = try await Self.loaded()
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(model.confirmation == .all(count: 2))
    await store.failNextWrite()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    Self.expectDeleteFailed(model, failures: 1)
  }

  @Test
  func `a count before Delete All that fails says nothing was deleted, and plays failure`() async throws {
    let (model, store) = try await Self.loaded()
    await store.failNextWrite()
    model.requestDeleteAll()
    await model.completeWrite()
    #expect(model.writeFailureCopy == .countFailed)
    #expect(model.writeFailures == 1)
    #expect(model.confirmation == nil)
  }

  @Test
  func `a delete from detail that fails says so in the detail, plays failure, and keeps the entry`() async throws {
    let (model, store) = try await Self.loaded()
    model.open(Self.entries[0])
    await store.failNextWrite()
    model.requestDelete(Self.entries[0].id)
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    Self.expectDeleteFailed(model, failures: 1)
    let detail = try #require(JournalView(model: model).detailView(for: .entry(Self.entries[0].id)))
    #expect(detail.failure == .deleteFailed)
  }

  /// Each failure plays the haptic again, and one that works clears the
  /// line but plays nothing.
  @Test
  func `every failed write plays failure once, and a write that works clears the line`() async throws {
    let (model, store) = try await Self.loaded()
    for attempt in 1 ... 2 {
      await store.failNextWrite()
      model.delete(Self.entries[0])
      await model.completeWrite()
      #expect(model.writeFailures == attempt)
    }
    model.delete(Self.entries[0])
    await model.completeWrite()
    #expect(model.writeFailureCopy == nil)
    #expect(model.writeFailures == 2)
    #expect(model.entries.map(\.id) == [Self.entries[1].id])
  }

  @Test(arguments: [NoteWrite.save, .delete])
  func `a note written from the Journal that fails says so, announces it, and plays failure`(
    write: NoteWrite,
  ) async throws {
    let record = NoteEditorRecord()
    let store = await JournalModels.gated(holding: Self.noted)
    let model = try JournalModel(
      store: store,
      decks: JournalModels.library(),
      calendar: JournalModels.london(),
      announce: { record.record($0) },
    )
    await model.load()
    model.open(Self.noted[0])
    model.editNote(Self.noted[0].id)
    let editor = try #require(model.noteEditor)
    editor.draft = "A change the journal will refuse."
    await store.failNextWrite()
    switch write {
    case .save: editor.requestSave()
    case .delete: editor.requestDelete()
    }
    await editor.completeRequest()
    #expect(editor.failure == .unavailable)
    #expect(editor.failureFeedback == 1)
    #expect(record.posted == [.saveFailed])
    #expect(model.noteEditor === editor, "the editor stays open on the draft, so nothing typed is lost")
    #expect(model.noteSaves == 0, "no success haptic")
    #expect(await store.entries() == Self.noted, "the note is as it was")
  }

  /// The view plays the failure token on the model's count of failed
  /// writes, and the editor on its own. `ImageRenderer` plays no haptic,
  /// so the wiring is read from the source, whole lines only.
  @Test
  func `the Journal and the note editor play the failure token on their counts of failed writes`() throws {
    let journal = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/JournalFeature/JournalView.swift")
    #expect(journal.contains(".sensoryFeedback(Haptics.failed, trigger: model.writeFailures)"))
    let editor = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/JournalFeature/NoteEditorScreen.swift")
    #expect(editor.contains(".sensoryFeedback(Haptics.failed, trigger: model.failureFeedback)"))
  }

  /// An entry's page says a failed delete under its last button, and the
  /// editor a failed save where Save was, so either could be below the screen
  /// (UX-5).
  @Test
  func `an entry's page and the note editor scroll to the line that says a write failed`() throws {
    let folder = "Packages/ChronoTarotKit/Sources/JournalFeature"
    let journal = try Repository.sourceLines("\(folder)/JournalView.swift")
    #expect(journal.contains(
      ".reveals(model.deleteFailed(for: id) ? JournalCopy.deleteFailed : nil, after: model.writeFailures)",
    ))
    let page = try Repository.sourceLines("\(folder)/JournalEntryDetailView.swift")
    let editor = try Repository.sourceLines("\(folder)/NoteEditorScreen.swift")
    #expect(page.contains(".revealed(as: failure)"))
    #expect(editor.contains(".revealed(as: failureLine)"))
    #expect(editor.contains(".reveals(failureLine, after: model.failureFeedback)"))
  }

  // MARK: Private

  /// Two entries, oldest first.
  private static let entries = JournalModels.entries(2)

  /// One entry with a note.
  private static let noted = [JournalEntry.fixture(id: SequentialIDs.id(1), note: "Kept.")]

  /// A model over a gated store holding ``entries``, loaded.
  private static func loaded() async throws -> (JournalModel, GatedReadJournalStore) {
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    return (model, store)
  }

  /// The model says the delete failed, in the catalog's words, has played
  /// failure `failures` times, and still lists every entry.
  private static func expectDeleteFailed(_ model: JournalModel, failures: Int) {
    #expect(model.writeFailureCopy == .deleteFailed)
    #expect(model.writeFailures == failures)
    #expect(Set(model.entries.map(\.id)) == Set(entries.map(\.id)), "no row left that the store kept")
    _ = JournalView(model: model).body
  }
}
