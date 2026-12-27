import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// Notes from Journal entry detail (FR-JRN-4): the editor is a model value
/// a dismissal clears (ARCH-11, docs/SPEC.md 2.3), and a saved note shows at
/// once in the list and the detail, even past the reload's window (re: #40,
/// PR #189 review).
@MainActor
struct JournalNotesTests {
  // MARK: Internal

  @Test
  func `detail opens the editor on the entry's note as the Journal holds it`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.noted)
    model.editNote(Self.noted.id)
    let editor = try #require(model.noteEditor)
    #expect(editor.entryID == Self.noted.id)
    #expect(editor.draft == "Asked about the move.")
    model.editNote(SequentialIDs.id(99))
    #expect(model.noteEditor === editor, "an entry the Journal does not hold opens nothing")
  }

  /// A swipe down sets the sheet's binding to `nil`, as Cancel does: the
  /// draft goes, nothing is written, and reopening shows the stored note.
  @Test
  func `dismissing the editor writes nothing, and reopening shows the stored note`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.noted)
    model.editNote(Self.noted.id)
    model.noteEditor?.draft = "A change never saved."
    model.noteEditor = nil
    #expect(await store.entries() == [Self.noted])
    model.editNote(Self.noted.id)
    #expect(model.noteEditor?.draft == "Asked about the move.")
    #expect(model.noteSaves == 0)
  }

  @Test
  func `a saved note shows in the list and the detail, closes the editor, and plays success`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.noted)
    model.editNote(Self.noted.id)
    let editor = try #require(model.noteEditor)
    editor.draft = "  Asked about the house.  "
    editor.requestSave()
    await editor.completeRequest()
    #expect(model.noteEditor == nil)
    #expect(model.noteSaves == 1)
    #expect(model.entries.first?.note == "Asked about the house.")
    #expect(model.days.first?.entries.first?.note == "Asked about the house.")
    #expect(model.detail(for: Self.noted.id, locale: Self.posix)?.note == "Asked about the house.")
  }

  /// A save that lands after its editor was swiped away closes no editor
  /// opened since, on another entry or the same one, so its draft is not
  /// lost (re: #235). The late note still shows, and counts once.
  @Test(arguments: [SequentialIDs.id(1), SequentialIDs.id(2)])
  func `a save that lands late leaves an editor opened since open, with its draft`(
    reopened: UUID,
  ) async throws {
    let saved = JournalModels.entries(2)
    let model = try await JournalModels.model(JournalModels.store(holding: saved))
    await model.load()
    model.open(saved[0])
    model.open(saved[1])
    model.editNote(saved[1].id)
    let first = try #require(model.noteEditor)
    first.draft = "Saved late."
    first.requestSave()
    model.noteEditor = nil
    model.editNote(reopened)
    let second = try #require(model.noteEditor)
    second.draft = "Still being written."
    await first.completeRequest()
    #expect(model.noteEditor === second)
    #expect(second.draft == "Still being written.")
    #expect(model.entries.map(\.note) == ["Saved late.", nil])
    #expect(model.detail(for: saved[1].id, locale: Self.posix)?.note == "Saved late.")
    #expect(model.noteSaves == 1)
    second.requestSave()
    await second.completeRequest()
    #expect(model.noteEditor == nil, "its own save closes it")
    #expect(model.noteSaves == 2)
  }

  /// The PR #189 review: an entry past the reload's window keeps its detail
  /// from the copy taken when it opened, so a note saved on it must update
  /// that copy, or the detail goes on showing the old note.
  @Test
  func `a note saved on an entry past the reload's window shows in its detail`() async throws {
    let entries = JournalModels.entries(60)
    let store = try await JournalModels.store(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await model.loadMore()
    let oldest = try #require(model.entries.last)
    model.open(oldest)
    try await store.append(JournalEntry.fixture(
      id: SequentialIDs.id(500),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
    ))
    await model.load()
    #expect(!model.entries.contains(oldest), "the window stops short of the oldest entry")
    model.editNote(oldest.id)
    model.noteEditor?.draft = "Seen at last."
    model.noteEditor?.requestSave()
    await model.noteEditor?.completeRequest()
    #expect(model.detail(for: oldest.id, locale: Self.posix)?.note == "Seen at last.")
  }

  /// A note changed elsewhere, such as from Draw, reaches an open detail
  /// past the window on the next reload, which reads only that entry.
  @Test
  func `a reload shows a note changed elsewhere in an open detail past the window`() async throws {
    let entries = JournalModels.entries(60)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await model.loadMore()
    let oldest = try #require(model.entries.last)
    model.open(oldest)
    await store.append(JournalEntry.fixture(
      id: SequentialIDs.id(500),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
    ))
    _ = try await store.setNote("Written in Draw.", forEntry: oldest.id)
    await model.load()
    #expect(model.detail(for: oldest.id, locale: Self.posix)?.note == "Written in Draw.")
    #expect(await store.fullReads == 0, "the reload never reads the whole journal (re: #182)")
    #expect(await store.holdingReads == 1)
  }

  /// An editor whose entry's detail is popped, such as by a delete, goes
  /// with it.
  @Test
  func `closing the detail closes its editor`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.noted)
    model.editNote(Self.noted.id)
    model.path = []
    #expect(model.noteEditor == nil)
  }

  @Test
  func `a failed save keeps the editor open and plays no success`() async throws {
    let model = try JournalModels.model(FailingJournalStore())
    model.open(Self.noted)
    model.editNote(Self.noted.id)
    let editor = try #require(model.noteEditor)
    editor.draft = "Not this time."
    editor.requestSave()
    await editor.completeRequest()
    #expect(model.noteEditor === editor)
    #expect(model.noteSaves == 0)
    #expect(editor.failure == .unavailable)
  }

  // MARK: Private

  private static let posix = Locale(identifier: "en_US_POSIX")

  private static let noted = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[16],
    cardTitle: "The Tower",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
    note: "Asked about the move.",
  )
}
