import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// The one note editor, which Journal entry detail and Draw's card detail
/// both present (FR-JRN-4, FR-DRAW-6): it saves the cleaned draft, deletes
/// the note, and reports a failed write rather than closing (FR-JRN-9,
/// ARCH-9).
@MainActor
struct NoteEditorModelTests {
  // MARK: Internal

  @Test
  func `the draft starts as the stored note, or empty`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    #expect(Self.editor(store, entry: Self.noted).model.draft == "Asked about the move.")
    #expect(Self.editor(store, entry: Self.plain).model.draft.isEmpty)
  }

  /// Saving writes the cleaned draft, hands back exactly what was stored,
  /// and counts the success so the owner plays its haptic (UX-5).
  @Test
  func `saving writes the cleaned draft and reports exactly what was stored`() async throws {
    let store = try await JournalModels.store(holding: [Self.plain])
    let editor = Self.editor(store, entry: Self.plain)
    editor.model.draft = "  hi\u{0007}\n\n\n\nthere  "
    editor.model.requestSave()
    await editor.model.completeRequest()
    let stored = try #require(await store.entries().first)
    #expect(stored.note == "hi\n\nthere")
    #expect(editor.record.saved == [stored])
    #expect(editor.model.failure == nil)
    #expect(!editor.model.isSaving)
  }

  /// Save writes the draft as it was when Save was tapped (re: #199). What
  /// is typed after that is still in the field if the save fails.
  @Test
  func `what is typed after Save is tapped is not saved, and is kept if the save fails`() async {
    let store = await JournalModels.gated(holding: [Self.noted])
    let editor = Self.editor(store, entry: Self.noted)
    editor.model.draft = "As tapped."
    editor.model.requestSave()
    editor.model.draft = "Typed since."
    await store.failNextWrite()
    await editor.model.completeRequest()
    #expect(editor.model.draft == "Typed since.")
    #expect(editor.record.saved.isEmpty)
    editor.model.draft = "Tapped again."
    editor.model.requestSave()
    editor.model.draft = "Typed again."
    await editor.model.completeRequest()
    #expect(editor.record.saved.map(\.note) == ["Tapped again."])
    #expect(await store.entries().first?.note == "Tapped again.")
  }

  @Test
  func `a draft of only white space deletes the note`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let editor = Self.editor(store, entry: Self.noted)
    editor.model.draft = " \n\t "
    #expect(editor.model.canSave, "a blank draft differs from the note, so saving deletes it")
    editor.model.requestSave()
    await editor.model.completeRequest()
    #expect(await store.entries().first?.note == nil)
    #expect(editor.record.saved.map(\.note) == [nil])
  }

  @Test
  func `delete note stores no note`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let editor = Self.editor(store, entry: Self.noted)
    #expect(editor.model.canDelete)
    editor.model.draft = "An unsaved change."
    editor.model.requestDelete()
    await editor.model.completeRequest()
    #expect(await store.entries().first?.note == nil)
    #expect(editor.record.saved.map(\.note) == [nil])
  }

  @Test
  func `there is no note to delete when the entry has none`() async throws {
    let store = try await JournalModels.store(holding: [Self.plain])
    let editor = Self.editor(store, entry: Self.plain)
    #expect(!editor.model.canDelete)
    editor.model.requestDelete()
    #expect(editor.model.request == nil, "a delete with no note is refused")
  }

  /// Saving is offered only when it would change the note: never for a
  /// draft that cleans to the note already stored, and never mid-save.
  @Test
  func `saving is offered only for a draft that changes the note, and not while saving`() async {
    let store = GatedReadJournalStore()
    await store.append(Self.noted)
    let editor = Self.editor(store, entry: Self.noted)
    #expect(!editor.model.canSave, "the draft is the note")
    editor.model.draft = "  Asked about the move.\n\n\n"
    #expect(!editor.model.canSave, "the draft cleans to the note")
    editor.model.draft = "Asked about the house."
    #expect(editor.model.canSave)
    editor.model.requestSave()
    #expect(editor.model.isSaving)
    #expect(!editor.model.canSave, "no second save while one runs")
    #expect(!editor.model.canDelete, "no delete while a save runs")
    editor.model.requestSave()
    editor.model.requestDelete()
    #expect(editor.model.request == .save, "a request while one waits changes nothing")
    await editor.model.completeRequest()
    await editor.model.completeRequest()
    #expect(editor.record.saved.count == 1, "one save, however often it is completed")
  }

  @Test
  func `the counter counts characters left after cleaning, and says when a draft is cut`() async throws {
    let store = try await JournalModels.store(holding: [Self.plain])
    let model = Self.editor(store, entry: Self.plain).model
    #expect(model.remaining == 500)
    model.draft = "👨‍👩‍👧‍👦 ab"
    #expect(model.remaining == 496, "an emoji family is one character")
    #expect(!model.wasShortened)
    model.draft = String(repeating: "a", count: 501)
    #expect(model.wasShortened)
    #expect(model.remaining == 0)
  }

  /// A write that fails keeps the editor open with the draft, says why on
  /// screen and to VoiceOver, plays the failure haptic, and reports no save
  /// (FR-JRN-9, ARCH-9).
  @Test
  func `a failed save keeps the draft, says why, and reports nothing saved`() async {
    let editor = Self.editor(FailingJournalStore(), entry: Self.plain)
    editor.model.draft = "Kept for another try."
    editor.model.requestSave()
    await editor.model.completeRequest()
    #expect(editor.model.failure == .unavailable)
    #expect(editor.model.draft == "Kept for another try.")
    #expect(editor.model.failureFeedback == 1)
    #expect(editor.record.posted == [.saveFailed])
    #expect(editor.record.saved.isEmpty)
    #expect(editor.model.canSave, "the wearer can try again")
  }

  @Test
  func `a failed delete says why and reports nothing saved`() async {
    let editor = Self.editor(FailingJournalStore(), entry: Self.noted)
    editor.model.requestDelete()
    await editor.model.completeRequest()
    #expect(editor.model.failure == .unavailable)
    #expect(editor.record.posted == [.saveFailed])
    #expect(editor.record.saved.isEmpty)
  }

  @Test
  func `the next save that works clears the failure`() async throws {
    let store = RecoveringJournalStore(failures: 1)
    let editor = Self.editor(store, entry: Self.plain)
    // The first call fails, so the entry is appended after it.
    editor.model.draft = "Second time lucky."
    editor.model.requestSave()
    await editor.model.completeRequest()
    #expect(editor.model.failure == .unavailable)
    try await store.append(Self.plain)
    editor.model.requestSave()
    await editor.model.completeRequest()
    #expect(editor.model.failure == nil)
    #expect(editor.record.saved.map(\.note) == ["Second time lucky."])
  }

  /// An entry deleted while its note was open says so in a line of its own.
  @Test
  func `a note for an entry gone from the journal says the entry no longer exists`() async {
    let store = InMemoryJournalStore()
    let editor = Self.editor(store, entry: Self.plain)
    editor.model.draft = "Too late."
    editor.model.requestSave()
    await editor.model.completeRequest()
    #expect(editor.model.failure == .missing)
    #expect(editor.record.posted == [.entryGone])
    #expect(NoteEditorModel.failureCopy(.missing) == .entryGone)
    #expect(NoteEditorModel.failureCopy(.unavailable) == .saveFailed)
    #expect(NoteEditorModel.failureCopy(.unreadable) == .saveFailed)
    #expect(NoteEditorModel.failureCopy(.duplicate) == .saveFailed)
  }

  @Test
  func `completing with nothing requested writes nothing`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let editor = Self.editor(store, entry: Self.noted)
    await editor.model.completeRequest()
    #expect(editor.record.saved.isEmpty)
    #expect(await store.entries() == [Self.noted])
  }

  // MARK: Private

  private static let plain = JournalEntry.fixture(id: SequentialIDs.id(1))
  private static let noted = JournalEntry.fixture(id: SequentialIDs.id(2), note: "Asked about the move.")

  /// An editor of `entry`'s note on `store`, and the record of what it
  /// reported.
  private static func editor(
    _ store: any JournalStore,
    entry: JournalEntry,
  ) -> (model: NoteEditorModel, record: NoteEditorRecord) {
    let record = NoteEditorRecord()
    let model = NoteEditorModel(
      store: store,
      entryID: entry.id,
      note: entry.note,
      announce: record.record,
      onSaved: record.record,
    )
    return (model, record)
  }
}
