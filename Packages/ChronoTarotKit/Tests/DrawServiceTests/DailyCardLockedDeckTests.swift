import DeckLibrary
import DeckStore
import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawService

/// Today's card, drawn from a deck the wearer then lost (IAP-4, IAP-8,
/// docs/adr/0035): it keeps the words the journal saved, and its art goes.
struct DailyCardLockedDeckTests {
  @Test
  func `today's card from a deck lost to a refund keeps its words and gives up its art`() async throws {
    let entitlements = FakeEntitlementProvider(owned: ["premium-test"])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(choices: [.activeDeck: "premium-test"]),
      entitlements: entitlements,
    )
    let service = LibraryDrawService(
      library: library,
      journal: InMemoryJournalStore(),
      generator: SeededGenerator(seed: 7),
      settings: InMemorySettingsStore(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { DailyCards.evening },
    )
    let drawn = try await service.drawCardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(drawn.deck?.imageURL.pathComponents.contains("premium-test") == true)
    let entryID = try #require(drawn.entryID)
    await entitlements.setOwned([])
    let read = try #require(try await service.cardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork))
    #expect(read.entryID == entryID)
    #expect(read.name == drawn.name)
    #expect(read.meaning == drawn.meaning)
    #expect(read.deck == nil, "seed 7 draws a card the deck does not preview")
  }
}
