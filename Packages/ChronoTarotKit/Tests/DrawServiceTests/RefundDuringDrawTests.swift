import DeckLibrary
import DeckStore
import Foundation
import Journal
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DrawService

/// A refund that lands while a card is being drawn (IAP-4). The draw is not
/// lost: the deck was the wearer's when the draw asked for it, so the card is
/// that deck's, art and all, and the next draw is the free deck's.
struct RefundDuringDrawTests {
  // MARK: Internal

  @Test(arguments: RefundMoment.allCases)
  func `a refund during a draw loses no card, and all that is shown and saved is of the deck it began with`(
    moment: RefundMoment,
  ) async throws {
    let journal = InMemoryJournalStore()
    let (service, library) = Self.refunded(as: moment, journal: journal)
    let draw = try await service.draw()
    let deck = try await library.deck(id: Self.premium)
    let card = deck.card(draw.card.position)
    #expect(draw.card.position.rawValue == Self.seedSevenCard, "the generator is asked once")
    #expect(!deck.manifest.previewCards.contains(card.position), "a preview card's art is never refused")
    #expect(draw.card == card)
    #expect(draw.deckName == deck.manifest.name)
    #expect(draw.theme == deck.manifest.theme)
    #expect(draw.aspectRatio == deck.manifest.aspectRatio)
    #expect(draw.imageURL.pathComponents.suffix(3) == [Self.premium, "cards", "\(Self.seedSevenCard).heic"])
    #expect(await journal.entries() == [
      Self.entry(of: card, in: deck, orientation: draw.orientation, kind: .ordinary),
    ])
  }

  @Test(arguments: RefundMoment.allCases)
  func `a refund as today's card is drawn loses no card, and today still has one`(
    moment: RefundMoment,
  ) async throws {
    let journal = InMemoryJournalStore()
    let (service, library) = Self.refunded(as: moment, journal: journal)
    let drawn = try await service.drawCardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork)
    let deck = try await library.deck(id: Self.premium)
    let card = try deck.card(#require(CardPosition(rawValue: Self.seedSevenCard)))
    #expect(drawn.isNew)
    #expect(drawn.name == card.name)
    #expect(drawn.meaning == card.meaning(drawn.orientation).text)
    #expect(drawn.deckName == deck.manifest.name)
    let art = try #require(drawn.deck)
    #expect(art.theme == deck.manifest.theme)
    #expect(art.aspectRatio == deck.manifest.aspectRatio)
    #expect(art.keywords == card.meaning(drawn.orientation).keywords)
    #expect(art.imageURL.pathComponents.suffix(3) == [Self.premium, "cards", "\(Self.seedSevenCard).heic"])
    // Asked again, today's card is the same one: its words, without the art.
    let again = try await service.drawCardOfTheDay(now: DailyCards.evening, calendar: DailyCards.newYork)
    #expect(!again.isNew)
    #expect(again.entryID == drawn.entryID)
    #expect(again.name == drawn.name)
    #expect(again.deck == nil)
    #expect(await journal.entries() == [
      Self.entry(of: card, in: deck, orientation: drawn.orientation, kind: .daily),
    ])
  }

  @Test(arguments: RefundMoment.allCases)
  func `the draw after the refund is the free deck's`(moment: RefundMoment) async throws {
    let journal = InMemoryJournalStore()
    let (service, library) = Self.refunded(as: moment, journal: journal)
    _ = try await service.draw()
    let next = try await service.draw()
    let free = try await library.defaultDeck()
    #expect(next.deckName == free.manifest.name)
    #expect(next.card == free.card(next.card.position))
    #expect(next.imageURL.pathComponents.contains(free.manifest.id))
    #expect(await journal.entries().map(\.deckID) == [Self.premium, free.manifest.id])
  }

  // MARK: Private

  /// The deck refunded, which the wearer has chosen.
  private static let premium = "premium-test"

  /// The first card seed 7 draws: not one the deck previews.
  private static let seedSevenCard = "wands.09"

  /// A draw service and the library it draws from, whose wearer loses the
  /// premium deck they chose at `moment` of their first draw.
  private static func refunded(
    as moment: RefundMoment,
    journal: any JournalStore,
  ) -> (service: LibraryDrawService, library: DeckLibrary) {
    let entitlements = FakeEntitlementProvider(owned: [premium])
    let settings = InMemorySettingsStore(choices: [.activeDeck: premium])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: settings,
      entitlements: moment == .ownershipRead ? RefundingEntitlements(entitlements: entitlements) : entitlements,
    )
    let service = LibraryDrawService(
      library: library,
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: moment == .reversalsRead
        ? RefundingSettings(settings: settings, entitlements: entitlements)
        : settings,
      makeID: SequentialIDs().next,
      timeZone: { DailyCards.newYork.timeZone },
      now: { DailyCards.evening },
    )
    return (service, library)
  }

  /// The one entry a draw of `card` from `deck` saves.
  private static func entry(
    of card: ResolvedCard,
    in deck: ResolvedDeck,
    orientation: Orientation,
    kind: JournalEntry.Kind,
  ) -> JournalEntry {
    JournalEntry(
      id: SequentialIDs.id(1),
      position: card.position,
      orientation: orientation,
      drawnAt: DailyCards.evening,
      timeZoneID: "America/New_York",
      deckID: deck.manifest.id,
      deckName: deck.manifest.name,
      cardTitle: card.name,
      meaning: card.meaning(orientation).text,
      kind: kind,
      note: nil,
    )
  }
}
