import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// Two editors of one note (re: PR #198 review): Draw's card detail and the
/// Journal's entry detail each open the editor on their own copy of the
/// note. An editor reads the note as the journal holds it when it opens, so
/// one opened from a stale copy starts from the stored note and its Save
/// never overwrites the other's edit with the old text.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct NoteEditorRefreshTests {
  // MARK: Internal

  @Test
  func `an editor opened on a stale note starts from the note the journal holds`() async throws {
    let store = try await JournalModels.store(holding: [Self.entry])
    _ = try await store.setNote("Edited in the Journal.", forEntry: Self.entry.id)
    let editor = Self.editor(store, note: "Written in Draw.")
    await editor.loadStored()
    #expect(editor.stored == "Edited in the Journal.")
    #expect(editor.draft == "Edited in the Journal.")
    #expect(!editor.canSave, "nothing has changed since the stored note")
  }

  @Test
  func `a draft the wearer has already changed is kept`() async throws {
    let store = try await JournalModels.store(holding: [Self.entry])
    _ = try await store.setNote("Edited in the Journal.", forEntry: Self.entry.id)
    let editor = Self.editor(store, note: "Written in Draw.")
    editor.draft = "Typed before the read."
    await editor.loadStored()
    #expect(editor.draft == "Typed before the read.")
    #expect(editor.stored == "Edited in the Journal.", "Delete Note still knows the note exists")
  }

  @Test
  func `a draft typed while the stored note is being read is kept`() async throws {
    let store = await JournalModels.gated(holding: [Self.entry])
    let edited = JournalEntry.fixture(id: Self.entry.id, note: "Edited in the Journal.")
    await store.holdNextHolding(answering: [edited])
    let editor = Self.editor(store, note: "Written in Draw.")
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await editor.loadStored() }
      try await waitUntil("the journal holds the check") { await store.isHoldingHeld }
      editor.draft = "Typed during the read."
      await store.releaseHolding()
    }
    #expect(editor.draft == "Typed during the read.")
    #expect(editor.stored == "Edited in the Journal.")
  }

  @Test
  func `a save that lands while the stored note is being read is not undone by the read`() async throws {
    let store = await JournalModels.gated(holding: [Self.entry])
    await store.holdNextHolding(answering: [Self.entry])
    let editor = Self.editor(store, note: "Written in Draw.")
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await editor.loadStored() }
      try await waitUntil("the journal holds the check") { await store.isHoldingHeld }
      editor.draft = "Saved during the read."
      editor.requestSave()
      await editor.completeRequest()
      await store.releaseHolding()
    }
    #expect(editor.stored == "Saved during the read.", "the read answered from before the save")
    #expect(editor.draft == "Saved during the read.")
    #expect(!editor.canSave)
  }

  @Test
  func `an entry the journal no longer holds, or cannot read, leaves the editor as it opened`() async {
    let gone = Self.editor(InMemoryJournalStore(), note: "Written in Draw.")
    await gone.loadStored()
    #expect(gone.draft == "Written in Draw.")
    let unreadable = Self.editor(FailingJournalStore(), note: "Written in Draw.")
    await unreadable.loadStored()
    #expect(unreadable.draft == "Written in Draw.")
    #expect(unreadable.failure == nil, "a read is not a write; the save reports what fails")
  }

  // MARK: Private

  private static let entry = JournalEntry.fixture(id: SequentialIDs.id(4), note: "Written in Draw.")

  /// An editor of `entry`'s note opened on `note`, whose reports go nowhere.
  private static func editor(_ store: any JournalStore, note: String?) -> NoteEditorModel {
    NoteEditorModel(store: store, entryID: entry.id, note: note, announce: NoteEditorRecord().record) { _ in
      // The saves are tested elsewhere.
    }
  }
}
