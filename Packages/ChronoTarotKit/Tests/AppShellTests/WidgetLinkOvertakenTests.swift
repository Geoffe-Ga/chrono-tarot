import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
import Widgets
@testable import AppShell

/// A widget's link whose read of the journal answers late, after something
/// newer happened: it must not undo that (FR-SYS-4, docs/adr/0033).
@Suite(.timeLimit(.minutes(5)))
@MainActor
struct WidgetLinkOvertakenTests {
  // MARK: Internal

  /// What the first link's read answers, once released. Each changes the
  /// screen in its own way.
  enum LateAnswer: CaseIterable {
    case card
    case noCard
    case failure
  }

  /// As SwiftUI does with a task keyed on the links taken, the second tap
  /// cancels the first link's task, whose read is still in the journal.
  @Test(arguments: LateAnswer.allCases)
  func `a link overtaken by the next changes nothing when its read answers`(late: LateAnswer) async throws {
    let journal = ScriptedJournalStore()
    let first = Self.card(1)
    let second = Self.card(2)
    try await journal.append(first)
    try await journal.append(second)
    let app = try WidgetRoot(journal: journal)
    let root = app.root
    let firstURL = try Self.url(of: late == .noCard ? SequentialIDs.id(99) : first.id)
    let secondURL = try Self.url(of: second.id)
    await journal.holdNextHolding(failing: late == .failure, pastCancellation: true)
    root.open(firstURL)
    let overtaken = Call { await root.followLink() }
    try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
    overtaken.cancel()
    root.open(secondURL)
    await root.followLink()
    #expect(root.journal.path == [.entry(second.id)], "the second link is followed")
    #expect(await journal.isHoldingHeld, "the first link's read has still to answer")
    await journal.releaseHolding()
    try await overtaken.value("the first link's read ends")
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.path == [.entry(second.id)], "the later tap wins")
    #expect(!root.draw.showsDailyUnreadable)
  }

  /// The card's detail is open past the page the Journal has loaded, where
  /// only the detail holds its entry, and the wearer taps the widget again as
  /// its note is being saved.
  @Test
  func `a note saved while a link's read is held shows in the detail it opens`() async throws {
    let journal = ScriptedJournalStore()
    let card = Self.card(1)
    let root = try await Self.rootPastPage(card, in: journal)
    let link = try Self.url(of: card.id)
    root.open(link)
    await root.followLink()
    await root.reloadJournal()
    try #require(!root.journal.entries.contains { $0.id == card.id }, "the card is past the loaded page")
    try #require(root.journal.path == [.entry(card.id)])
    await journal.holdNextHolding()
    root.open(link)
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
      root.journal.editNote(card.id)
      root.journal.noteEditor?.draft = "Saved during the read."
      root.journal.noteEditor?.requestSave()
      await root.journal.noteEditor?.completeRequest()
      #expect(root.journal.noteSaves == 1)
      #expect(root.journal.noteEditor == nil, "a closed editor does not stop the link")
      await journal.releaseHolding()
    }
    #expect(root.journal.path == [.entry(card.id)])
    // An editor opens on the note the detail shows.
    root.journal.editNote(card.id)
    #expect(root.journal.noteEditor?.stored == "Saved during the read.")
  }

  /// The Journal is read again between the save and the link's answer, as it
  /// is when the wearer swipes away and back, and then holds the note itself
  /// (re: #240).
  @Test
  func `a note saved and read again while a link's read is held shows in the detail it opens`() async throws {
    let journal = ScriptedJournalStore()
    let card = Self.card(1)
    let root = try await Self.rootPastPage(card, in: journal)
    let link = try Self.url(of: card.id)
    root.open(link)
    await root.followLink()
    await journal.holdNextHolding()
    root.open(link)
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
      root.journal.editNote(card.id)
      root.journal.noteEditor?.draft = "Saved during the read."
      root.journal.noteEditor?.requestSave()
      await root.journal.noteEditor?.completeRequest()
      await root.reloadJournal()
      await journal.releaseHolding()
    }
    root.journal.editNote(card.id)
    #expect(root.journal.noteEditor?.stored == "Saved during the read.")
  }

  /// The card is on show on Draw, and its note is saved there while the link
  /// to it is read. The Journal has not heard of that save (re: #240).
  @Test
  func `a note saved on Draw while a link's read is held shows in the detail it opens`() async throws {
    let journal = ScriptedJournalStore()
    let card = Self.card(1)
    let root = try await Self.rootPastPage(card, in: journal)
    await root.pageChanged()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    try #require(root.draw.revealedEntryID == card.id)
    root.draw.showInfo()
    let link = try Self.url(of: card.id)
    await journal.holdNextHolding()
    root.open(link)
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      try await waitUntil("the journal holds the check") { await journal.isHoldingHeld }
      root.draw.editNote()
      if let target = root.draw.noteEditor {
        let editor = root.noteEditor(for: target) { root.draw.noteSaved($0, from: target) }
        editor.draft = "Saved on Draw."
        editor.requestSave()
        await editor.completeRequest()
      }
      #expect(root.draw.savedNotes == 1)
      await journal.releaseHolding()
    }
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.path == [.entry(card.id)])
    root.journal.editNote(card.id)
    #expect(root.journal.noteEditor?.stored == "Saved on Draw.")
  }

  /// The wearer swipes the Journal's editor away while its save runs, and is
  /// on Draw when it lands, after the reload that leaving the Journal starts.
  /// They then change the note on Draw, and the link's card is opened before
  /// the reload that asks for has begun. The Journal's own save is then the
  /// older of the two (re: #242).
  @Test
  func `a link opens the note last saved on Draw, not an older one saved in the Journal`() async throws {
    let journal = ScriptedJournalStore()
    let card = Self.card(1)
    let root = try await Self.rootPastPage(card, in: journal)
    let link = try Self.url(of: card.id)
    root.open(link)
    await root.followLink()
    await root.reloadJournal()
    root.journal.editNote(card.id)
    let late = try #require(root.journal.noteEditor)
    late.draft = "Saved in the Journal."
    late.requestSave()
    root.journal.noteEditor = nil
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    await root.reloadJournal()
    await late.completeRequest()
    root.draw.requestCardOfTheDay()
    await root.draw.completeRequestedDraw()
    root.draw.showInfo()
    root.draw.editNote()
    let target = try #require(root.draw.noteEditor)
    let editor = root.noteEditor(for: target) { root.draw.noteSaved($0, from: target) }
    editor.draft = "Changed on Draw."
    editor.requestSave()
    await editor.completeRequest()
    try #require(await journal.holding([card.id]).map(\.note) == ["Changed on Draw."])
    root.open(link)
    await root.followLink()
    #expect(root.journal.path == [.entry(card.id)])
    root.journal.editNote(card.id)
    #expect(root.journal.noteEditor?.stored == "Changed on Draw.")
  }

  // MARK: Private

  /// A root over `journal`, which holds `card` and a page of newer draws.
  private static func rootPastPage(
    _ card: JournalEntry,
    in journal: ScriptedJournalStore,
  ) async throws -> CompositionRoot {
    try await journal.append(card)
    for number in 1 ... JournalModel.pageSize {
      try await journal.append(.fixture(
        id: SequentialIDs.id(UInt64(number)),
        drawnAt: WidgetRoot.noon.addingTimeInterval(Double(number)),
      ))
    }
    return try WidgetRoot(journal: journal).root
  }

  private static func card(_ number: UInt8) -> JournalEntry {
    .fixture(
      id: UUID(uuid: (0xCA, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number)),
      drawnAt: WidgetRoot.noon.addingTimeInterval(-3600 * Double(number)),
      kind: .daily,
    )
  }

  /// The URL a widget showing the entry `id` carries.
  private static func url(of id: UUID) throws -> URL {
    try #require(CardOfTheDayLink.card(id).url)
  }
}
