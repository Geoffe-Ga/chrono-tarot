import DrawFeature
import Foundation
import Journal
import JournalFeature
import Settings
import Testing
import TestSupport
@testable import AppShell

/// A note added from Draw's card detail (FR-DRAW-6, FR-JRN-4): the root
/// builds the Journal area's editor on the one store, so the note is saved
/// where the Journal lists it, Draw shows it, and the Journal reloads
/// (ARCH-1, docs/adr/0026).
@MainActor
struct CompositionRootNoteTests {
  // MARK: Internal

  @Test
  func `a note saved from Draw's detail lands in the shared store, shows on detail, and reloads the Journal`(
  ) async throws {
    let root = try Self.root()
    await root.draw.draw()
    await root.draw.finishReveal()
    root.draw.showInfo()
    root.draw.editNote()
    let target = try #require(root.draw.noteEditor)
    let before = root.journalReloadKey
    let editor = root.noteEditor(for: target) { note in
      root.draw.noteSaved(note, forEntry: target.entryID)
    }
    #expect(editor.entryID == SequentialIDs.id(1), "the editor writes the entry the draw saved")
    editor.draft = "  Asked about the move.  "
    editor.requestSave()
    await editor.completeRequest()
    #expect(root.draw.revealedNote == "Asked about the move.", "the store's cleaned note")
    #expect(root.draw.noteEditor == nil)
    #expect(root.journalReloadKey != before, "a note saved from Draw reloads the Journal (SPEC 6.1)")
    await root.reloadJournal()
    #expect(root.journal.entries.map(\.note) == ["Asked about the move."])
  }

  // MARK: Private

  /// A root over the fixture deck, seeded with 7, with a journal in memory.
  private static func root() throws -> CompositionRoot {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .gmt
    return try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 1_800_000_000) },
      calendar: gregorian,
    )
  }
}
