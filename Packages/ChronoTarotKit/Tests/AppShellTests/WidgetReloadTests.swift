import DrawFeature
import Foundation
import Journal
import JournalFeature
import Testing
import TestSupport
@testable import AppShell

/// The card-of-the-day widget is reloaded whenever today's card may have
/// changed, and not when it cannot have (FR-SYS-4, docs/adr/0033).
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct WidgetReloadTests {
  @Test
  func `drawing the card of the day reloads the widget once, and showing it again does not`() async throws {
    let journal = SteeredJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.drawCardOfTheDay()
    #expect(await journal.saves == 1)
    #expect(app.reloads == 1)
    app.root.draw.returnToDrawControl()
    // A turn the first draw never freed would hold this one for ever.
    try await Call { await app.drawCardOfTheDay() }.value("today's card shows again")
    #expect(app.root.draw.phase == .revealed)
    #expect(app.reloads == 1)
  }

  /// FR-DAY-4: an intent's draw is an ordinary one, so neither it nor Draw's
  /// orb changes what the widget shows.
  @Test
  func `an ordinary draw, from Draw or an intent, reloads nothing`() async throws {
    let journal = SteeredJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.root.draw.draw()
    _ = await app.root.intents.draw()
    #expect(await journal.saves == 2)
    #expect(app.reloads == 0)
  }

  @Test
  func `deleting an entry, and deleting all, each reload the widget`() async throws {
    let journal = InMemoryJournalStore()
    let app = try WidgetRoot(journal: journal)
    await app.drawCardOfTheDay()
    await app.root.journal.load()
    try app.root.journal.delete(#require(app.root.journal.entries.first))
    await app.root.journal.completeWrite()
    #expect(await journal.count() == 0)
    #expect(app.reloads == 2)
    app.root.journal.confirm(.all(count: 0))
    await app.root.journal.completeWrite()
    #expect(app.reloads == 3)
  }

  @Test
  func `a note, which the widget never shows, reloads nothing`() async throws {
    let app = try WidgetRoot(journal: InMemoryJournalStore())
    await app.drawCardOfTheDay()
    let id = try #require(app.root.draw.revealedEntryID)
    _ = try await app.root.journalStore.setNote("Mine.", forEntry: id)
    #expect(app.reloads == 1)
  }

  /// Nor is a reload asked for before the write has landed: here it never
  /// does.
  @Test
  func `a write that fails reloads nothing`() async throws {
    let app = try WidgetRoot(journal: FailingJournalStore())
    let daily = JournalEntry.fixture(kind: .daily)
    await #expect(throws: JournalError.unavailable) { try await app.root.journalStore.append(daily) }
    await #expect(throws: JournalError.unavailable) { try await app.root.journalStore.delete([daily.id]) }
    await #expect(throws: JournalError.unavailable) { try await app.root.journalStore.deleteAll() }
    #expect(app.reloads == 0)
  }

  /// Midnight, a new time zone and a clock set all arrive as a change of day.
  @Test
  func `a new day, zone or clock reloads the widget, and so does coming to the front`() async throws {
    let app = try WidgetRoot(journal: InMemoryJournalStore()) { changed in
      await changed()
      await changed()
    }
    await app.root.followDays()
    #expect(app.reloads == 2)
    await app.root.activityChanged(isActive: false)
    #expect(app.reloads == 2)
    await app.root.activityChanged(isActive: true)
    #expect(app.reloads == 3)
  }

  /// Every read goes through unchanged.
  @Test
  func `the wrapped journal answers as the journal does`() async throws {
    let daily = JournalEntry.fixture(id: SequentialIDs.id(1), kind: .daily)
    let ordinary = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: Date(timeIntervalSince1970: 60))
    let inner = InMemoryJournalStore()
    let store = WidgetReloadingJournalStore(wrapping: inner) {
      // Not counted here.
    }
    try await store.append(daily)
    try await store.append(ordinary)
    #expect(try await store.entries() == [daily, ordinary])
    #expect(try await store.page(newestFirstFrom: 0, limit: 1) == [ordinary])
    #expect(try await store.count() == 2)
    #expect(try await store.holding([ordinary.id]) == [ordinary])
    #expect(try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture) == [daily])
  }

  /// Only the live app may tell WidgetKit, so its line is read, not run.
  @Test
  func `the live app reloads the widget by its kind, through WidgetKit`() throws {
    let live = "Packages/ChronoTarotKit/Sources/AppShell/Live"
    #expect(try Repository.sourceLines("\(live)/CompositionRoot+Live.swift")
      .contains("reloadWidgets: WidgetReload.cardOfTheDay,"))
    let reload = try Repository.sourceLines("\(live)/WidgetReload.swift")
    #expect(reload.contains("WidgetCenter.shared.reloadTimelines(ofKind: CardOfTheDayTimeline.kind)"))
    #expect(reload.contains("WidgetCenter.shared.invalidateRelevance(ofKind: CardOfTheDayTimeline.kind)"))
  }
}
