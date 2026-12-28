import DeckLibrary
import DecksFeature
import DeckStore
import Foundation
import Journal
import JournalFeature
import ReferenceFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

/// The whole app over a deck the wearer does not own (IAP-8, docs/adr/0035):
/// the root hands the Decks list the store, and has Reference and the
/// Journal read again when what is owned changes.
@MainActor
struct LockedDeckRootTests {
  // MARK: Internal

  @Test
  func `buying a deck in Decks takes its preview out of Reference, and leaves the deck in use alone`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: "2,99 €"])
    let root = Self.root(entitlements)
    await root.decks.load()
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    #expect(root.reference.lockedDeckRows.map(\.count) == [4])
    let keys = (root.pageKey, root.journalReloadKey)
    root.decks.open(Self.premium)
    await root.decks.loadPage()
    root.decks.requestPurchase()
    await root.decks.completePurchase()
    #expect(await entitlements.ownedDecks(among: []) == .known([Self.premium]))
    #expect(root.pageKey != keys.0, "the root view's task is keyed on it")
    #expect(root.journalReloadKey != keys.1, "and the Journal's on this")
    await root.pageChanged()
    #expect(root.reference.lockedDeckRows.isEmpty)
    #expect(root.decks.activeDeckID == "development")
  }

  /// Every file the app offers of the lost deck, from Reference's lists and
  /// details and the Journal's rows, is one of its preview cards.
  @Test
  func `after a refund no screen is handed the art of a card the lost deck does not preview`() async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let journal = InMemoryJournalStore()
    let root = Self.root(entitlements, choices: [.activeDeck: Self.premium], journal: journal)
    for (index, position) in CardPosition.allCases.enumerated() {
      try await journal.append(.fixture(
        id: SequentialIDs.id(UInt64(index + 1)),
        position: position,
        deckID: Self.premium,
      ))
    }
    await root.decks.load()
    await entitlements.setOwned([])
    await root.decks.load()
    root.navigation.selectedArea = .reference
    await root.pageChanged()
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    while root.journal.entries.count < CardPosition.allCases.count {
      let loaded = root.journal.entries.count
      await root.journal.loadMore()
      try #require(root.journal.entries.count > loaded)
    }

    let reference = root.reference
    let lists = CardGroup.allCases.flatMap(reference.rows(in:)) + reference.rows(inLockedDeck: Self.premium)
    let details = CardPosition.allCases.flatMap { position in
      [reference.detail(for: position), reference.detail(for: position, inLockedDeck: Self.premium)]
    }
    let urls = lists.map(\.thumbnailURL) + details.compactMap { $0?.imageURL }
      + root.journal.entries.compactMap { root.journal.thumbnail(for: $0)?.url }
    let shown = urls.filter { $0.pathComponents.contains(Self.premium) }
      .map { $0.deletingPathExtension().lastPathComponent }
    #expect(Set(shown) == ["major.04", "major.05", "cups.01", "swords.01"])
    #expect(shown.count == 12, "four rows and four details in Reference, and four rows in the Journal")
  }

  /// The Journal keeps its rows while another page is on screen, and finds
  /// art only once it is back.
  @Test
  func `a deck lost while the Journal is off screen has given up its art before the wearer comes back`() async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let lost = JournalEntry.fixture(id: SequentialIDs.id(1), deckID: Self.premium)
    let kept = JournalEntry.fixture(id: SequentialIDs.id(2), deckID: "development")
    let journal = InMemoryJournalStore()
    for entry in [lost, kept] {
      try await journal.append(entry)
    }
    let root = Self.root(entitlements, journal: journal)
    await root.decks.load()
    root.navigation.selectedArea = .journal
    await root.reloadJournal()
    #expect(root.journal.thumbnail(for: lost) != nil)
    root.navigation.selectedArea = .draw
    await entitlements.setOwned([])
    await root.decks.load()
    await root.reloadJournal()
    #expect(root.journal.entries.count == 2)
    #expect(root.journal.thumbnail(for: lost) == nil)
    #expect(root.journal.thumbnail(for: kept) != nil, "the free deck's rows keep theirs")
  }

  // MARK: Private

  private static let premium = "premium-test"

  private static func root(
    _ entitlements: FakeEntitlementProvider,
    choices: [SettingChoice: String] = [:],
    journal: any JournalStore = InMemoryJournalStore(),
  ) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: BundleDeckSource(roots: [Repository.developmentDecks]),
      entitlements: entitlements,
      journal: journal,
      settings: InMemorySettingsStore(choices: choices),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
