import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
@testable import AppShell

/// A note saved in the Journal while Draw reads the same card (re: #240):
/// Draw's read may answer with the note as it was before the save, and must
/// not put it on show.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct JournalNoteOnDrawTests {
  // MARK: Internal

  /// The wearer asks for today's card, swipes to the Journal while it is
  /// still being read, edits or deletes its note there, and comes back, all
  /// before that read answers.
  @Test(arguments: ["Edited in the Journal.", nil])
  func `today's card, read since before its note was saved in the Journal, shows the saved note`(
    note: String?,
  ) async throws {
    let shown = try await Self.todaysCardOnShow()
    let root = shown.root
    root.draw.returnToDrawControl()
    await shown.journal.holdNextDailyRead()
    root.draw.requestCardOfTheDay()
    // A `Call`, because a turn the first request never freed would hold this
    // one for ever.
    let request = Call { await root.draw.completeRequestedDraw() }
    try await waitUntil("the journal holds the read of today's card") { await shown.journal.isDailyReadHeld }
    root.navigation.selectedArea = .journal
    await root.pageChanged()
    await root.reloadJournal()
    await Self.editor(on: shown.entryID, in: root, saving: note)?.completeRequest()
    #expect(root.journal.noteSaves == 1)
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    #expect(root.draw.phase == .idle, "today's card is still being read")
    await shown.journal.releaseDailyRead()
    try await request.value("today's card is read")
    #expect(root.draw.revealedEntryID == shown.entryID)
    #expect(root.draw.revealedNote == note)
    #expect(root.draw.savedNotes == 0, "no save of Draw's, so no haptic of its own")
  }

  /// The wearer swipes the Journal's editor away while its save runs, and is
  /// back on Draw when it lands.
  @Test
  func `a Journal save that lands with its card on Draw shows there`() async throws {
    let shown = try await Self.todaysCardOnShow()
    let root = shown.root
    let editor = await Self.leaveSaving("Saved late.", on: shown.entryID, in: root)
    await root.pageChanged()
    #expect(root.draw.revealedNote == "First.")
    await editor?.completeRequest()
    #expect(root.draw.revealedNote == "Saved late.")
    #expect(root.draw.savedNotes == 0)
  }

  /// The same, landing while Draw, back on screen, reads its card's note.
  @Test
  func `a Journal save that lands while Draw reads the note is not undone by that read`() async throws {
    let shown = try await Self.todaysCardOnShow()
    let root = shown.root
    let editor = await Self.leaveSaving("Saved late.", on: shown.entryID, in: root)
    await shown.journal.holdNextHolding()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await root.pageChanged() }
      try await waitUntil("the journal holds the check") { await shown.journal.isHoldingHeld }
      await editor?.completeRequest()
      await shown.journal.releaseHolding()
    }
    #expect(root.draw.revealedNote == "Saved late.")
  }

  /// Only the card whose note was saved changes.
  @Test
  func `a note saved in the Journal on another card changes nothing on Draw`() async throws {
    let shown = try await Self.todaysCardOnShow()
    let root = shown.root
    let other = SequentialIDs.id(99)
    try await shown.journal.append(.fixture(id: other, drawnAt: WidgetRoot.noon.addingTimeInterval(-60)))
    let editor = await Self.leaveSaving("Another card's.", on: other, in: root)
    await editor?.completeRequest()
    #expect(root.journal.noteSaves == 1)
    #expect(root.draw.revealedEntryID == shown.entryID)
    #expect(root.draw.revealedNote == "First.")
  }

  // MARK: Private

  /// Today's card on Draw, in the app `root` over `journal`, saved as
  /// `entryID`.
  private struct CardOnShow {
    let root: CompositionRoot
    let journal: ScriptedJournalStore
    let entryID: UUID
  }

  /// An app with today's card on Draw, whose note is "First.".
  private static func todaysCardOnShow() async throws -> CardOnShow {
    let journal = ScriptedJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.drawCardOfTheDay()
    await app.root.draw.finishReveal()
    let entryID = try #require(app.root.draw.revealedEntryID)
    _ = try await journal.setNote("First.", forEntry: entryID)
    await app.root.pageChanged()
    try #require(app.root.draw.revealedNote == "First.")
    return CardOnShow(root: app.root, journal: journal, entryID: entryID)
  }

  /// The Journal's editor on the entry `id`, asked to save `note`, or to
  /// delete the note if `nil`.
  private static func editor(on id: UUID, in root: CompositionRoot, saving note: String?) -> NoteEditorModel? {
    if let entry = root.journal.entries.first(where: { $0.id == id }) {
      root.journal.open(entry)
    }
    root.journal.editNote(id)
    let editor = root.journal.noteEditor
    if let note {
      editor?.draft = note
      editor?.requestSave()
    } else {
      editor?.requestDelete()
    }
    return editor
  }

  /// Asks the Journal to save `note` on the entry `id`, puts the editor away
  /// and selects Draw, before the save has run.
  private static func leaveSaving(
    _ note: String,
    on id: UUID,
    in root: CompositionRoot,
  ) async -> NoteEditorModel? {
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    let editor = editor(on: id, in: root, saving: note)
    root.journal.noteEditor = nil
    root.navigation.selectedArea = .draw
    return editor
  }
}
