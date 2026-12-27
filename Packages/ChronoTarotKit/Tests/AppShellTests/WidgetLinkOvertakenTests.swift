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
  @Test(.timeLimit(.minutes(1)), arguments: LateAnswer.allCases)
  func `a link overtaken by the next changes nothing when its read answers`(late: LateAnswer) async throws {
    let journal = ScriptedJournalStore()
    let first = Self.card(1)
    let second = Self.card(2)
    try await journal.append(first)
    try await journal.append(second)
    let app = try WidgetRoot(journal: journal)
    let root = app.root
    // Read before anything is held, so nothing between may throw.
    let firstURL = try Self.url(of: late == .noCard ? SequentialIDs.id(99) : first.id)
    let secondURL = try Self.url(of: second.id)
    await journal.holdNextHolding(failing: late == .failure)
    root.open(firstURL)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      while await !journal.isHoldingHeld, !Task.isCancelled {
        await Task.yield()
      }
      group.cancelAll()
      root.open(secondURL)
      await root.followLink()
      #expect(root.journal.path == [.entry(second.id)], "the second link is followed")
      await journal.releaseHolding()
    }
    #expect(root.navigation.selectedArea == .journal)
    #expect(root.journal.path == [.entry(second.id)], "the later tap wins")
    #expect(!root.draw.showsDailyUnreadable)
  }

  /// The card's detail is open past the page the Journal has loaded, where
  /// only the detail holds its entry, and the wearer taps the widget again as
  /// its note is being saved.
  @Test(.timeLimit(.minutes(1)))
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
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      while await !journal.isHoldingHeld, !Task.isCancelled {
        await Task.yield()
      }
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
  @Test(.timeLimit(.minutes(1)))
  func `a note saved and read again while a link's read is held shows in the detail it opens`() async throws {
    let journal = ScriptedJournalStore()
    let card = Self.card(1)
    let root = try await Self.rootPastPage(card, in: journal)
    let link = try Self.url(of: card.id)
    root.open(link)
    await root.followLink()
    await journal.holdNextHolding()
    root.open(link)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      while await !journal.isHoldingHeld, !Task.isCancelled {
        await Task.yield()
      }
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
  @Test(.timeLimit(.minutes(1)))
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
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      while await !journal.isHoldingHeld, !Task.isCancelled {
        await Task.yield()
      }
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
