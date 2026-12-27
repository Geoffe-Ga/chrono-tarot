import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
import Widgets
@testable import AppShell

/// An entry deleted in the Journal while Draw, or a widget's link, reads it
/// (re: #242): the read may answer with the entry as it was before the
/// delete, which must not bring it back. Today then has no card, and Draw
/// invites (docs/SPEC.md 7.5, docs/adr/0032).
@MainActor
struct JournalDeleteOnDrawTests {
  // MARK: Internal

  /// Each way the Journal deletes.
  enum Deletion: CaseIterable {
    case swipe
    case selection
    case all
  }

  /// The wearer asks for today's card, swipes to the Journal while it is
  /// still being read, deletes it there, and comes back, all before that
  /// read answers.
  @Test(.timeLimit(.minutes(1)), arguments: Deletion.allCases)
  func `today's card, read since before it was deleted in the Journal, is not shown`(
    deletion: Deletion,
  ) async throws {
    let journal = ScriptedJournalStore()
    let root = try await Self.rootWithTodaysCard(in: journal)
    await Self.whileTodaysCardIsRead(by: root, from: journal) {
      await Self.delete(Self.today, by: deletion, in: root)
    }
    #expect(await journal.count() == 0, "deleted, and nothing drawn in its place")
    #expect(root.draw.phase == .idle, "the draw control, not the deleted card")
    #expect(root.draw.dailyStatus == .invitation)
    #expect(root.draw.revealedCard == nil)
    #expect(!root.draw.showsDailyUnreadable)
  }

  /// Two cards can count as today's, such as after a flight west, and the
  /// newest is shown. With that one deleted, the other is today's.
  @Test(.timeLimit(.minutes(1)))
  func `today's card deleted while it was read gives way to an older one that is still today's`() async throws {
    let journal = ScriptedJournalStore()
    let older = Self.daily(2, hoursAgo: 2)
    try await journal.append(older)
    let root = try await Self.rootWithTodaysCard(in: journal)
    await Self.whileTodaysCardIsRead(by: root, from: journal) {
      await Self.delete(Self.today, by: .swipe, in: root)
    }
    #expect(root.draw.phase == .revealed)
    #expect(root.draw.revealedEntryID == older.id)
  }

  /// Only the deleted entry goes.
  @Test(.timeLimit(.minutes(1)))
  func `today's card still shows after another entry was deleted while it was read`() async throws {
    let journal = ScriptedJournalStore()
    let other = JournalEntry.fixture(id: SequentialIDs.id(99), drawnAt: WidgetRoot.noon.addingTimeInterval(-60))
    try await journal.append(other)
    let root = try await Self.rootWithTodaysCard(in: journal)
    await Self.whileTodaysCardIsRead(by: root, from: journal) {
      await Self.delete(other, by: .swipe, in: root)
    }
    #expect(await journal.entries().map(\.id) == [Self.today.id])
    #expect(root.draw.phase == .revealed)
    #expect(root.draw.revealedEntryID == Self.today.id)
  }

  /// The wearer is back on Draw, which has asked about today, when the
  /// delete lands.
  @Test
  func `a delete that lands with Draw on screen has it ask about today again`() async throws {
    let journal = ScriptedJournalStore()
    let root = try await Self.rootWithTodaysCard(in: journal)
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    root.journal.delete(Self.today)
    root.navigation.selectedArea = .draw
    await root.pageChanged()
    #expect(root.draw.dailyStatus != .invitation)
    let key = root.pageKey
    await root.journal.completeWrite()
    try #require(root.pageKey != key, "the root view's task is keyed on it")
    await root.pageChanged()
    #expect(root.draw.dailyStatus == .invitation)
  }

  /// The widget's card is deleted in the Journal while the link to it is
  /// read: as for one deleted before, Draw opens with the invitation.
  @Test(.timeLimit(.minutes(1)))
  func `a widget link's card deleted while it was read opens Draw's invitation, not its detail`() async throws {
    let journal = ScriptedJournalStore()
    let root = try await Self.rootWithTodaysCard(in: journal)
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    await journal.holdNextHolding()
    try root.open(#require(CardOfTheDayLink.card(Self.today.id).url))
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.followLink() }
      while await !journal.isHoldingHeld, !Task.isCancelled {
        await Task.yield()
      }
      await Self.delete(Self.today, by: .swipe, in: root)
      await journal.releaseHolding()
    }
    #expect(root.journal.path.isEmpty)
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.phase == .idle)
    #expect(root.draw.dailyStatus == .invitation)
  }

  // MARK: Private

  private static let today = daily(1, hoursAgo: 1)

  private static func daily(_ number: UInt64, hoursAgo hours: Double) -> JournalEntry {
    .fixture(id: SequentialIDs.id(number), drawnAt: WidgetRoot.noon.addingTimeInterval(-3600 * hours), kind: .daily)
  }

  /// A root over `journal`, which holds today's card, on Draw's draw
  /// control.
  private static func rootWithTodaysCard(in journal: ScriptedJournalStore) async throws -> CompositionRoot {
    try await journal.append(today)
    let root = try WidgetRoot(journal: journal).root
    await root.pageChanged()
    try #require(root.draw.dailyStatus != .invitation)
    return root
  }

  /// Asks Draw for today's card and, while `journal` holds that read, goes
  /// to the Journal, runs `change` there, and comes back.
  private static func whileTodaysCardIsRead(
    by root: CompositionRoot,
    from journal: ScriptedJournalStore,
    _ change: () async -> Void,
  ) async {
    await journal.holdNextDailyRead()
    root.draw.requestCardOfTheDay()
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await root.draw.completeRequestedDraw() }
      while await !journal.isDailyReadHeld, !Task.isCancelled {
        await Task.yield()
      }
      root.navigation.selectedArea = .journal
      await root.pageChanged()
      await root.reloadJournal()
      await change()
      root.navigation.selectedArea = .draw
      await root.pageChanged()
      #expect(root.draw.phase == .idle, "today's card is still being read")
      await journal.releaseDailyRead()
    }
  }

  /// Deletes `entry` in the Journal, as `deletion` does.
  private static func delete(_ entry: JournalEntry, by deletion: Deletion, in root: CompositionRoot) async {
    switch deletion {
    case .swipe:
      root.journal.delete(entry)

    case .selection:
      root.journal.beginSelecting()
      root.journal.toggle(entry.id)
      root.journal.confirm(.selected(root.journal.selection))

    case .all:
      root.journal.confirm(.all(count: 1))
    }
    await root.journal.completeWrite()
  }
}
