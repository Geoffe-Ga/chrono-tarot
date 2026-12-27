import Foundation
import Journal
import Testing
@testable import DrawService

/// FR-DAY-2: today's card stays until the wearer's next local day, flown east
/// or west, and with the clock set back. `DailyCardPeriodTests` covers the
/// day itself; these cover the journal's entries read through it.
@Suite(.timeLimit(.minutes(1)))
struct DailyCardTravelTests {
  /// The issue's example: New York at 21:00, then Paris, where it is already
  /// the 25th. The card stays until the 24th has ended in New York.
  @Test
  func `drawn in New York at 21, the card is still today's in Paris until its day ends`() async throws {
    let service = try DailyCards.service(journal: InMemoryJournalStore())
    let drawn = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    let landed = DailyCards.evening.addingTimeInterval(2.5 * 3600)
    let there = try await DailyCards.draw(from: service, now: landed, calendar: DailyCards.paris)
    #expect(there.entryID == drawn.entryID)
    #expect(there.moonPhase == drawn.moonPhase, "the stamp is the day's it was drawn on")
    let next = DailyCards.evening.addingTimeInterval(3 * 3600)
    #expect(try await service.cardOfTheDay(now: next, calendar: DailyCards.paris) == nil)
    let second = try await DailyCards.draw(from: service, now: next, calendar: DailyCards.paris)
    #expect(second.isNew)
    #expect(second.entryID != drawn.entryID)
  }

  /// Flown west, the wearer's date goes back to one that may have a card of
  /// its own. The newest stays, so the flight changes nothing.
  @Test
  func `flown west, the card last drawn stays today's through the end of its date`() async throws {
    let service = try DailyCards.service(journal: InMemoryJournalStore())
    let eve = try DailyCards.instant("2026-12-24T09:00:00+01:00")
    let christmas = try DailyCards.instant("2026-12-25T01:00:00+01:00")
    let first = try await DailyCards.draw(from: service, now: eve, calendar: DailyCards.paris)
    let second = try await DailyCards.draw(from: service, now: christmas, calendar: DailyCards.paris)
    #expect(first.entryID != second.entryID)
    // 21:00 on the 24th in New York, when both cards' dates are current.
    let landed = try DailyCards.instant("2026-12-24T21:00:00-05:00")
    #expect(try await service.cardOfTheDay(now: landed, calendar: DailyCards.newYork)?.entryID == second.entryID)
    let lastMoment = try DailyCards.instant("2026-12-25T23:59:59-05:00")
    #expect(try await service.cardOfTheDay(now: lastMoment, calendar: DailyCards.newYork)?.entryID == second.entryID)
    let next = try DailyCards.instant("2026-12-26T00:00:00-05:00")
    #expect(try await service.cardOfTheDay(now: next, calendar: DailyCards.newYork) == nil)
  }

  /// A clock that ran three days ahead leaves a card dated the 27th. Set
  /// right, the 24th has none, and can have its own; the 27th finds its card.
  @Test
  func `with the clock set back, today can have its card, and the later date keeps its own`() async throws {
    let service = try DailyCards.service(journal: InMemoryJournalStore())
    let ahead = DailyCards.evening.addingTimeInterval(3 * 86400)
    let future = try await DailyCards.draw(from: service, now: ahead, calendar: DailyCards.newYork)
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork) == nil)
    let today = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(today.isNew)
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork)?.entryID == today
      .entryID)
    #expect(try await service.cardOfTheDay(now: ahead, calendar: DailyCards.newYork)?.entryID == future.entryID)
  }
}
