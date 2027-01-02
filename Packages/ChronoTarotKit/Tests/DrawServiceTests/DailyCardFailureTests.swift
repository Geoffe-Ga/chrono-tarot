import DeckLibrary
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawService

/// The card of the day when its save fails, when the journal cannot be read,
/// when it was deleted, and when its deck is gone (ADR-0032).
@Suite(.timeLimit(.minutes(5)))
struct DailyCardFailureTests {
  @Test
  func `a daily card that cannot be saved is shown unsaved, and today still has none`() async throws {
    let journal = SteeredJournalStore()
    let service = try DailyCards.service(journal: journal)
    await journal.refuseSaves(true)
    let unsaved = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(unsaved.isNew)
    #expect(!unsaved.saved)
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork) == nil)
    await journal.refuseSaves(false)
    let saved = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(saved.isNew)
    #expect(saved.saved)
  }

  /// Drawing without knowing could make a second card for the day.
  @Test
  func `when the journal cannot be read, nothing is drawn`() async throws {
    let service = try DailyCards.service(journal: UnavailableJournalStore())
    await #expect(throws: JournalError.unopenable) {
      try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork)
    }
    await #expect(throws: DailyDrawError.journalUnreadable(.unopenable)) {
      try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    }
    let first = try await service.draw()
    #expect(first.card.position.rawValue == "wands.09", "the generator was not touched")
  }

  @Test
  func `a deck that cannot load is a typed error, and nothing is drawn or saved`() async {
    let journal = SteeredJournalStore()
    let service = DailyCards.service(over: FixtureDeckSource(packs: []), journal: journal)
    await #expect(throws: DailyDrawError.deckUnavailable(.noFreeDeck)) {
      try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    }
    #expect(await journal.saves == 0)
  }

  @Test
  func `a deleted daily card is gone, and today can have another`() async throws {
    let journal = InMemoryJournalStore()
    let service = try DailyCards.service(journal: journal)
    let drawn = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    try await journal.delete([#require(drawn.entryID)])
    #expect(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork) == nil)
    let another = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(another.isNew)
    #expect(await journal.entries().map(\.id) == [another.entryID])
  }

  /// The card stays today's, in the words the journal kept. It is never
  /// swapped for one from a deck that is still here.
  @Test
  func `a card whose deck is gone is still today's, as the journal kept it, without its art`() async throws {
    let entry = JournalEntry.fixture(
      orientation: .reversed,
      cardTitle: "XIII",
      drawnAt: DailyCards.evening,
      deckName: "Gone Deck",
      timeZoneID: "America/New_York",
      deckID: "gone",
      meaning: "As it was.",
      kind: .daily,
      note: "Mine.",
    )
    let service = try DailyCards.service(journal: SteeredJournalStore(holding: [entry]))
    let card = try await DailyCards.draw(from: service, now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(!card.isNew)
    #expect(card.name == "XIII")
    #expect(card.spokenName == "XIII")
    #expect(card.orientation == .reversed)
    #expect(card.meaning == "As it was.")
    #expect(card.deckName == "Gone Deck")
    #expect(card.note == "Mine.")
    #expect(card.deck == nil)
  }
}
