import DrawFeature
import Journal
import JournalFeature
import Testing
import TestSupport
@testable import AppShell

/// What a press of the draw control finds open: a note being written stays,
/// and the press is dropped; a question the Journal asks is put away
/// (FR-SYS-5, docs/adr/0034).
@MainActor
struct DrawControlNoteTests {
  // MARK: Internal

  @Test
  func `a question the Journal was asking is dropped, and nothing is deleted`() async throws {
    let journal = SteeredJournalStore(holding: [Self.saved])
    let root = try WidgetRoot(journal: journal).root
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    root.journal.open(Self.saved)
    root.journal.requestDelete(Self.saved.id)
    #expect(root.journal.confirmation != nil)
    root.drawFromControl()
    #expect(root.journal.confirmation == nil)
    #expect(await journal.entries().map(\.id) == [Self.saved.id])
  }

  /// A draft lives only in its editor. The press is dropped, not kept.
  @Test
  func `a note being written over Draw's card stays, and nothing is drawn`() async throws {
    let journal = SteeredJournalStore()
    let root = try WidgetRoot(journal: journal).root
    await root.draw.draw()
    await root.draw.finishReveal()
    root.draw.showInfo()
    root.draw.editNote()
    let editor = try #require(root.draw.noteEditor)
    root.drawFromControl()
    #expect(root.draw.noteEditor == editor)
    #expect(root.draw.destination != nil)
    root.draw.noteEditor = nil
    await root.draw.completeRequestedDraw()
    #expect(await journal.saves == 1, "only the draw before the press")
  }

  @Test
  func `a note being written in the Journal stays, and nothing is drawn`() async throws {
    let journal = SteeredJournalStore(holding: [Self.saved])
    let root = try WidgetRoot(journal: journal).root
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    root.journal.open(Self.saved)
    root.journal.editNote(Self.saved.id)
    let editor = try #require(root.journal.noteEditor)
    root.drawFromControl()
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.noteEditor === editor)
    root.journal.noteEditor = nil
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    await root.draw.completeRequestedDraw()
    #expect(await journal.saves == 0)
  }

  // MARK: Private

  private static let saved = JournalEntry.fixture(id: SequentialIDs.id(77), drawnAt: WidgetRoot.noon)
}
