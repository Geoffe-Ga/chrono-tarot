import Foundation
import SwiftUI
import Testing
import TestSupport
@testable import DrawFeature

/// A note on the drawn card from its detail (FR-DRAW-6, FR-JRN-4): a saved
/// card opens the editor AppShell hands in on its entry, a card that was not
/// saved cannot take one, a save shows on detail and is counted for the
/// Journal's reload, and the editor goes with detail (ARCH-11).
@MainActor
struct DrawNoteTests {
  // MARK: Internal

  @Test
  func `a saved card's detail opens the note editor on its entry, with no note yet`() async throws {
    let model = try await Self.detailShown()
    let entryID = try #require(model.revealedEntryID)
    #expect(entryID == SequentialIDs.id(1), "the entry the draw was saved as")
    #expect(model.canEditNote)
    model.editNote()
    #expect(model.noteEditor == NoteTarget(number: 1, entryID: entryID, note: nil))
    #expect(DrawScreen(model: model).doubleTap == nil, "Double Tap does nothing while the editor is up (UX-3)")
  }

  @Test
  func `a card that was not saved cannot take a note`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    #expect(model.revealedEntryID == nil)
    #expect(!model.canEditNote)
    model.editNote()
    #expect(model.noteEditor == nil, "there is no entry to note")
  }

  @Test
  func `the editor opens only over detail`() async throws {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.editNote()
    #expect(model.noteEditor == nil, "detail is not up")
  }

  @Test
  func `a saved note shows on detail, closes the editor, reopens with the note, and is counted`() async throws {
    let model = try await Self.detailShown()
    model.editNote()
    try model.noteSaved("Asked about the move.", from: #require(model.noteEditor))
    #expect(model.revealedNote == "Asked about the move.")
    #expect(model.noteEditor == nil)
    #expect(model.savedNotes == 1)
    model.editNote()
    #expect(model.noteEditor?.note == "Asked about the move.", "Edit Note starts from the saved note")
    try model.noteSaved(nil, from: #require(model.noteEditor))
    #expect(model.revealedNote == nil, "a deleted note leaves detail")
    #expect(model.savedNotes == 2)
  }

  /// The editor belongs to the Journal, so all it can tell Draw is what it
  /// saved, through the callback Draw hands it with the note to edit.
  @Test
  func `what the editor over detail saves is kept on the card it was opened for`() async throws {
    let model = try await Self.detailShown()
    model.editNote()
    let target = try #require(model.noteEditor)
    var edited: NoteTarget?
    var save: (@MainActor (String?) -> Void)?
    let view = DrawView(model: model) { EmptyView() } noteEditor: { target, saved in
      (edited, save) = (target, saved)
      return EmptyView()
    }
    _ = view.noteSheet(for: target)
    #expect(edited == target)
    let saveNote = try #require(save)
    saveNote("Asked about the move.")
    #expect(model.revealedNote == "Asked about the move.")
    #expect(model.noteEditor == nil, "its save closes it")
  }

  /// A save that lands after its editor was swiped away closes no editor
  /// opened on the card since, so its draft is not lost (re: #235). The note
  /// saved still shows, and counts once.
  @Test
  func `a save that lands late leaves an editor opened since on the same card open`() async throws {
    let model = try await Self.detailShown()
    model.editNote()
    let first = try #require(model.noteEditor)
    model.noteEditor = nil
    model.editNote()
    let second = try #require(model.noteEditor)
    model.noteSaved("Saved late.", from: first)
    #expect(model.noteEditor == second)
    #expect(model.revealedNote == "Saved late.")
    #expect(model.savedNotes == 1)
    model.noteSaved("Its own.", from: second)
    #expect(model.noteEditor == nil, "its own save closes it")
    #expect(model.savedNotes == 2)
  }

  @Test
  func `a save for a card no longer on show changes nothing on show, yet is counted`() async throws {
    let model = try await Self.detailShown()
    let first = try #require(model.revealedEntryID)
    model.returnToDrawControl()
    await model.draw()
    await model.finishReveal()
    #expect(model.revealedEntryID != first)
    model.noteSaved("Late.", from: Self.editor(on: first))
    #expect(model.revealedNote == nil)
    #expect(model.savedNotes == 1, "the Journal still reloads, so the note shows there")
  }

  @Test
  func `the editor goes with detail, by Done, by the system or by a new card, and a new card has no note`(
  ) async throws {
    let model = try await Self.detailShown()
    model.editNote()
    model.dismissDetail()
    #expect(model.noteEditor == nil, "Done")

    model.showInfo()
    model.editNote()
    model.destination = nil
    #expect(model.noteEditor == nil, "the system dismissed detail")

    model.showInfo()
    model.editNote()
    try model.noteSaved("Kept.", from: #require(model.noteEditor))
    model.editNote()
    await model.draw()
    #expect(model.noteEditor == nil, "a new card")
    #expect(model.revealedNote == nil, "the new card's entry has no note")
  }

  @Test
  func `detail reads Add Note without a note and Edit Note with one, and shows the note`() async throws {
    let model = try await Self.detailShown()
    let card = try #require(model.revealedCard)
    let bare = Self.view(card, note: nil)
    #expect(bare.noteActionCopy == .addNote)
    _ = bare.body
    let noted = Self.view(card, note: "Asked about the move.")
    #expect(noted.noteActionCopy == .editNote)
    #expect(noted.noteHint == Text(verbatim: ""), "a working action's title says what it does")
    _ = noted.body
    let unsaved = CardDetailView(
      detail: card,
      note: nil,
      isArtOpen: .constant(false),
      editNote: nil,
      done: Self.noAction,
    )
    #expect(unsaved.noteHint == DrawCopy.addNoteHint.text, "the hint says why the action is disabled")
    _ = unsaved.body
  }

  @Test
  func `the draw view lays out detail with the editor AppShell hands in`() async throws {
    let model = try await Self.detailShown()
    model.editNote()
    let detail = try #require(model.destination)
    let view = DrawView(model: model) { EmptyView() } noteEditor: { _, saved in
      Button("Save") { saved("Asked about the move.") }
    }
    _ = view.body
    _ = view.detailSheet(for: detail)
  }

  /// A note edited elsewhere, in the Journal, shows when Draw reads it back,
  /// only for the card on show, and counts as no save of Draw's.
  @Test
  func `a note read back from the journal shows on the card on show, and nowhere else`() async throws {
    let model = try await Self.detailShown()
    let entryID = try #require(model.revealedEntryID)
    model.noteSaved("Written in Draw.", from: Self.editor(on: entryID))
    model.noteRead("Edited in the Journal.", forEntry: entryID)
    #expect(model.revealedNote == "Edited in the Journal.")
    model.editNote()
    #expect(model.noteEditor?.note == "Edited in the Journal.", "Edit Note starts from the note read back")
    model.noteRead("Another entry's.", forEntry: SequentialIDs.id(99))
    #expect(model.revealedNote == "Edited in the Journal.")
    #expect(model.savedNotes == 1, "a read is not a save, so it neither plays the haptic nor reloads the Journal")
  }

  // MARK: Private

  /// A model with seed 7's first card drawn, saved and revealed, and its
  /// detail up.
  private static func detailShown() async throws -> DrawModel {
    let model = try DrawModels.fixture()
    await model.draw()
    await model.finishReveal()
    model.showInfo()
    return model
  }

  /// An editor opened on `entryID` that is no longer up.
  private static func editor(on entryID: UUID) -> NoteTarget {
    NoteTarget(number: 0, entryID: entryID, note: nil)
  }

  /// Card detail of `card` with `note`, whose actions do nothing.
  private static func view(_ card: CardDetail, note: String?) -> CardDetailView {
    CardDetailView(detail: card, note: note, isArtOpen: .constant(false), editNote: noAction, done: noAction)
  }

  /// What the actions of a detail under test do: nothing, since what they
  /// call is tested on the model.
  private static func noAction() {
    // The model's tests cover what the actions do.
  }
}
