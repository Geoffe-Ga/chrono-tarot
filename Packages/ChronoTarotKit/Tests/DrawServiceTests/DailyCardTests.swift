import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawService

/// The card of the day (docs/SPEC.md 7.5, ADR-0032): one per local day, with
/// the journal as the only record of it, drawn only when asked for.
@Suite(.timeLimit(.minutes(1)))
struct DailyCardTests {
  @Test
  func `today's card is drawn once, saved as the daily card, and is the same however often it is asked for`(
  ) async throws {
    let journal = InMemoryJournalStore()
    let service = try DailyCards.service(journal: journal)
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork) == nil)
    let drawn = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(drawn.isNew)
    let entry = try #require(await journal.entries().first)
    #expect(entry.kind == .daily)
    #expect(entry.drawnAt == DailyCards.evening)
    #expect(entry.timeZoneID == "America/New_York")
    #expect(drawn.entryID == entry.id)
    let later = DailyCards.evening.addingTimeInterval(3600)
    let again = try await DailyCards.draw(from: service, now: later, calendar: DailyCards.newYork)
    #expect(!again.isNew, "a second request finds the first one's card")
    #expect(again.entryID == entry.id)
    #expect(try await service.cardOfTheDay(now: later, calendar: DailyCards.newYork) == again)
    #expect(await journal.count() == 1)
  }

  /// The card read back shows what the card just drawn showed.
  @Test
  func `today's card reads back as it was drawn, with its note`() async throws {
    let journal = InMemoryJournalStore()
    let service = try DailyCards.service(journal: journal)
    let drawn = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    let id = try #require(drawn.entryID)
    _ = try await journal.setNote("Kept.", forEntry: id)
    let read = try #require(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork))
    #expect(read.name == drawn.name)
    #expect(read.spokenName == drawn.spokenName)
    #expect(read.orientation == drawn.orientation)
    #expect(read.meaning == drawn.meaning)
    #expect(read.deckName == drawn.deckName)
    #expect(read.moonPhase == drawn.moonPhase)
    #expect(read.deck == drawn.deck)
    #expect(read.deck != nil)
    #expect(read.saved)
    #expect(drawn.note == nil)
    #expect(read.note == "Kept.")
  }

  /// FR-DAY-3: a read, however often and on however many days, never draws.
  @Test
  func `asking whether today has a card never draws one`() async throws {
    let journal = SteeredJournalStore()
    let service = try DailyCards.service(journal: journal)
    for day in 0 ..< 3 {
      let now = DailyCards.evening.addingTimeInterval(Double(day) * 86400)
      #expect(try await service.cardOfTheDay(now: now, calendar: DailyCards.newYork) == nil)
    }
    #expect(await journal.saves == 0)
    // The generator was not touched either: the next draw is seed 7's first.
    let first = try await service.draw()
    #expect(first.card.position.rawValue == "wands.09")
  }

  /// The first request is held in its save until the second waits behind it,
  /// or, if nothing makes it wait, has reached a save of its own.
  @Test
  func `two requests at once make one card, and both are given it`() async throws {
    let journal = SteeredJournalStore()
    let service = try DailyCards.service(journal: journal)
    await journal.holdSaves()
    let first = DailyCards.request(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    let second = DailyCards.request(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    try await waitUntil("the second request waits its turn, or saves") {
      let waiting = await service.waitingForDailyTurn
      let saves = await journal.saves
      return waiting > 0 || saves >= 2
    }
    await journal.release()
    let cards = try await [first.value("the first request is answered"), second.value("the second request is answered")]
    #expect(cards[0].entryID == cards[1].entryID)
    #expect(cards.count { $0.isNew } == 1)
    #expect(await journal.count() == 1)
    #expect(await service.waitingForDailyTurn == 0)
    #expect(
      try await !DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork).isNew,
      "the turn is free",
    )
  }

  /// FR-DAY-4: an ordinary draw, however many, is never today's card.
  @Test
  func `ordinary draws are not cards of the day`() async throws {
    let journal = InMemoryJournalStore()
    let service = try DailyCards.service(journal: journal)
    _ = try await service.draw()
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork) == nil)
    let daily = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(daily.isNew)
    #expect(await Set(journal.entries().map(\.kind)) == [.ordinary, .daily])
  }

  /// The daily card is drawn from the deck the wearer chose, reversed as
  /// often as any draw: seed 7's second draw is reversed.
  @Test
  func `reversals apply to the card of the day as to any draw`() async throws {
    let service = try DailyCards.service(
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(on: [.reversals]),
    )
    _ = try await service.draw()
    let daily = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(daily.orientation == .reversed)
    let read = try #require(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork))
    #expect(read.orientation == .reversed)
    #expect(read.meaning == daily.meaning)
    #expect(read.deck?.keywords == daily.deck?.keywords)
  }
}
