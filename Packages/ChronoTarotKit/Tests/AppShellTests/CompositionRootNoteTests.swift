import DeckStore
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
@Suite(.timeLimit(.minutes(1)))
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
      root.draw.noteSaved(note, from: target)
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

  /// The card's note edited in the Journal shows on Draw when its page
  /// comes back, and Draw's editor then starts from it, so a Save there
  /// cannot overwrite the Journal's edit with the old note.
  @Test
  func `a note edited in the Journal shows on Draw when it comes back, and its editor starts from it`(
  ) async throws {
    let store = InMemoryJournalStore()
    let root = try Self.root(journal: store)
    await root.draw.draw()
    await root.draw.finishReveal()
    let entryID = try #require(root.draw.revealedEntryID)
    root.draw.noteSaved("Written in Draw.", from: NoteTarget(number: 1, entryID: entryID, note: nil))
    root.navigation.selectedArea = .journal
    await root.pageChanged()
    _ = try await store.setNote("Edited in the Journal.", forEntry: entryID)
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    #expect(root.draw.revealedNote == "Edited in the Journal.")
    root.draw.showInfo()
    root.draw.editNote()
    let target = try #require(root.draw.noteEditor)
    let editor = root.noteEditor(for: target) { _ in
      // Nothing is saved here.
    }
    await editor.loadStored()
    #expect(editor.draft == "Edited in the Journal.")
  }

  /// A read of the note that began before a save from Draw's own editor and
  /// answers after it must not put the old note back (re: #199).
  @Test
  func `a note read that lands after a save from Draw leaves the saved note on show`() async throws {
    let store = ScriptedJournalStore()
    let root = try Self.root(journal: store)
    await root.draw.draw()
    await root.draw.finishReveal()
    let entryID = try #require(root.draw.revealedEntryID)
    await store.holdNextHolding()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await root.pageChanged() }
      try await waitUntil("the journal holds the check") { await store.isHoldingHeld }
      let target = NoteTarget(number: 1, entryID: entryID, note: nil)
      let editor = root.noteEditor(for: target) { note in
        root.draw.noteSaved(note, from: target)
      }
      editor.draft = "Saved during the read."
      editor.requestSave()
      await editor.completeRequest()
      await store.releaseHolding()
    }
    #expect(root.draw.revealedNote == "Saved during the read.")
  }

  /// A read begun on an earlier visit to Draw, and answered after the note
  /// was edited in the Journal and Draw came back, must not put the old note
  /// back (re: #233). The view's task cancels it when the page changes.
  @Test
  func `a note read left over from an earlier visit to Draw changes nothing`() async throws {
    let store = ScriptedJournalStore()
    let root = try Self.root(journal: store)
    await root.draw.draw()
    await root.draw.finishReveal()
    let entryID = try #require(root.draw.revealedEntryID)
    await store.holdNextHolding(pastCancellation: true)
    let leftOver = Call { await root.pageChanged() }
    try await waitUntil("the journal holds the check") { await store.isHoldingHeld }
    leftOver.cancel()
    root.navigation.selectedArea = .journal
    await root.pageChanged()
    await root.journal.load()
    root.journal.editNote(entryID)
    root.journal.noteEditor?.draft = "Edited in the Journal."
    root.journal.noteEditor?.requestSave()
    await root.journal.noteEditor?.completeRequest()
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    #expect(root.draw.revealedNote == "Edited in the Journal.")
    #expect(await store.isHoldingHeld, "the read left over has still to answer")
    await store.releaseHolding()
    try await leftOver.value("the read left over ends")
    #expect(root.draw.revealedNote == "Edited in the Journal.")
  }

  /// A read of the note that fails leaves Draw showing the note it knew,
  /// and the next page return reads it again.
  @Test
  func `a note that cannot be read leaves Draw showing what it last knew`() async throws {
    let store = ScriptedJournalStore()
    let root = try Self.root(journal: store)
    await root.draw.draw()
    await root.draw.finishReveal()
    let entryID = try #require(root.draw.revealedEntryID)
    _ = try await store.setNote("First.", forEntry: entryID)
    await root.pageChanged()
    #expect(root.draw.revealedNote == "First.")
    _ = try await store.setNote("Second.", forEntry: entryID)
    await store.failNextHolding()
    await root.pageChanged()
    #expect(root.draw.revealedNote == "First.", "the read failed, so nothing on show changed")
    await root.pageChanged()
    #expect(root.draw.revealedNote == "Second.")
  }

  /// The editor Draw presents writes through the root's one store, so a
  /// note that store refuses is reported there as the Journal's editor
  /// reports it (FR-JRN-9): the line, the announcement and the failure
  /// haptic, with nothing handed back to Draw and no Journal reload.
  @Test(arguments: [true, false])
  func `a note from Draw's detail that the journal refuses says so, and Draw keeps what it showed`(
    saving: Bool,
  ) async throws {
    let root = try Self.root(journal: FailingJournalStore())
    let before = root.journalReloadKey
    var handedBack: [String?] = []
    let editor = root.noteEditor(for: NoteTarget(number: 1, entryID: SequentialIDs.id(1), note: "Kept.")) { note in
      handedBack.append(note)
    }
    editor.draft = "A change the journal will refuse."
    if saving {
      editor.requestSave()
    } else {
      editor.requestDelete()
    }
    await editor.completeRequest()
    #expect(editor.failure == .unavailable)
    #expect(editor.failureFeedback == 1)
    #expect(handedBack.isEmpty, "Draw is handed no note, so it keeps the one it showed")
    #expect(root.draw.savedNotes == 0, "no success haptic")
    #expect(root.journalReloadKey == before)
  }

  // MARK: Private

  /// A root over the fixture deck, seeded with 7, with a journal in memory.
  private static func root(journal: any JournalStore = InMemoryJournalStore()) throws -> CompositionRoot {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .gmt
    return try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      entitlements: FreeDeckEntitlementProvider(),
      journal: journal,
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
