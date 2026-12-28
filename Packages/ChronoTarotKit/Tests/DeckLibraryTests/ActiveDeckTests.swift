import DeckStore
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// Which deck is active, and how the catalog lists the decks (FR-DECK-1,
/// FR-DECK-2, IAP-7, IAP-8, docs/adr/0030), over a free fixture pack and
/// premium copies of it.
struct ActiveDeckTests {
  // MARK: Internal

  @Test
  func `with nothing chosen the free deck is active, even when a premium one is owned and comes first`() async throws {
    let library = try Self.library(owned: ["premium-a"])
    #expect(try await library.activeDeck().manifest.id == "fixture-deck")
  }

  @Test
  func `choosing an owned deck makes it active at once, and after a relaunch`() async throws {
    let settings = InMemorySettingsStore()
    let library = try Self.library(owned: ["premium-a"], settings: settings)
    #expect(try await library.activeDeck().manifest.id == "fixture-deck")
    try await library.choose(deck: "premium-a")
    #expect(try await library.activeDeck().manifest.id == "premium-a")
    let relaunched = try Self.library(owned: ["premium-a"], settings: settings)
    #expect(try await relaunched.activeDeck().manifest.id == "premium-a")
    try await relaunched.choose(deck: "fixture-deck")
    #expect(try await relaunched.activeDeck().manifest.id == "fixture-deck", "the free deck can be chosen again")
  }

  @Test
  func `a deck that is not owned cannot be made active, and the last choice stands`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "premium-a"])
    let library = try Self.library(owned: ["premium-a"], settings: settings)
    await #expect(throws: DeckLibraryError.deckNotOwned("premium-b")) { try await library.choose(deck: "premium-b") }
    await #expect(throws: DeckLibraryError.deckNotFound("no-such-deck")) {
      try await library.choose(deck: "no-such-deck")
    }
    #expect(await settings.value(of: .activeDeck) == "premium-a")
    #expect(try await library.activeDeck().manifest.id == "premium-a")
  }

  @Test
  func `a chosen deck no longer in the app falls back to the free deck, and the choice stays stored`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "gone-deck"])
    let library = try Self.library(owned: ["gone-deck"], settings: settings)
    #expect(try await library.activeDeck().manifest.id == "fixture-deck")
    #expect(try await library.decks().filter(\.isActive).map(\.id) == ["fixture-deck"])
    #expect(try await library.decks().allSatisfy { !$0.isChosen }, "there is no name to call it by")
    #expect(await settings.value(of: .activeDeck) == "gone-deck")
  }

  @Test
  func `a chosen deck no longer owned falls back to the free deck, and is active again once restored`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "premium-a"])
    let entitlements = FakeEntitlementProvider(owned: ["premium-a"])
    let library = try Self.library(settings: settings, entitlements: entitlements)
    #expect(try await library.activeDeck().manifest.id == "premium-a")
    await entitlements.setOwned([])
    #expect(try await library.activeDeck().manifest.id == "fixture-deck")
    #expect(await settings.value(of: .activeDeck) == "premium-a", "the choice is never overwritten")
    await entitlements.setOwned(["premium-a"])
    #expect(try await library.activeDeck().manifest.id == "premium-a")
  }

  /// So the app can tell the wearer which deck they lost (IAP-4).
  @Test
  func `the catalog marks the deck the wearer chose, whether or not it can be used`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "premium-a"])
    let entitlements = FakeEntitlementProvider(owned: ["premium-a"])
    let library = try Self.library(settings: settings, entitlements: entitlements)
    #expect(try await library.decks().filter(\.isChosen).map(\.id) == ["premium-a"])
    await entitlements.setOwned([])
    let lost = try #require(try await library.decks().first(where: \.isChosen))
    #expect(lost.id == "premium-a")
    #expect(!lost.isOwned)
    #expect(!lost.isActive)
  }

  @Test
  func `the active deck comes with every card's image, all of that deck, before and after a refund`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "premium-test"])
    let entitlements = FakeEntitlementProvider(owned: ["premium-test"])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: settings,
      entitlements: entitlements,
    )
    for id in ["premium-test", "development"] {
      let active = try await library.activeDeckWithImages()
      #expect(active.deck.manifest.id == id)
      for position in CardPosition.allCases {
        let url = active.images.url(.card, at: position)
        #expect(url?.pathComponents.suffix(3) == [id, "cards", "\(position.rawValue).heic"])
      }
      await entitlements.setOwned([])
    }
  }

  @Test
  func `the catalog lists owned decks first, then the others, each in the source's order`() async throws {
    let library = try Self.library(owned: ["premium-b"])
    #expect(try await library.decks() == [
      CatalogDeck(id: "fixture-deck", name: "Fixture Deck", isOwned: true, isActive: true, isChosen: false),
      CatalogDeck(id: "premium-b", name: "Fixture Deck", isOwned: true, isActive: false, isChosen: false),
      CatalogDeck(id: "premium-a", name: "Fixture Deck", isOwned: false, isActive: false, isChosen: false),
      CatalogDeck(id: "premium-c", name: "Fixture Deck", isOwned: false, isActive: false, isChosen: false),
    ])
  }

  /// IAP-7: only the free deck is owned, and no choice, stored or made,
  /// changes that.
  @Test
  func `for a wearer who has bought nothing, only the free deck is ever owned or active`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: "premium-a"])
    let library = try Self.library(settings: settings, entitlements: FreeDeckEntitlementProvider())
    #expect(try await library.decks().filter(\.isOwned).map(\.id) == ["fixture-deck"])
    #expect(try await library.activeDeck().manifest.id == "fixture-deck")
    await #expect(throws: DeckLibraryError.deckNotOwned("premium-a")) { try await library.choose(deck: "premium-a") }
  }

  @Test
  func `with no free deck there is no catalog to list`() async throws {
    let pack = try DeckLibraryTests.variant(of: "fixture-deck", id: "premium-a", access: DeckLibraryTests.premiumAccess)
    let library = DeckLibrary(source: FixtureDeckSource(packs: [pack]))
    await #expect(throws: DeckLibraryError.noFreeDeck) { try await library.decks() }
  }

  /// The generated premium pack goes through the whole path beside the free
  /// development pack, as in a Debug build of the app (IAP-11).
  @Test
  func `the premium test pack loads beside the development pack, and is locked until it is owned`() async throws {
    let entitlements = FakeEntitlementProvider()
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    #expect(try await library.decks() == [
      CatalogDeck(id: "development", name: "Development Deck", isOwned: true, isActive: true, isChosen: false),
      CatalogDeck(id: "premium-test", name: "Premium Test Deck", isOwned: false, isActive: false, isChosen: false),
    ])
    await entitlements.setOwned(["premium-test"])
    try await library.choose(deck: "premium-test")
    #expect(try await library.activeDeck().cards.count == 78)
    #expect(try await library.activeDeck().manifest.name == "Premium Test Deck")
  }

  // MARK: Private

  /// A library over three premium packs around one free one.
  private static func library(
    owned: Set<String>,
    settings: InMemorySettingsStore = InMemorySettingsStore(),
  ) throws -> DeckLibrary {
    try library(settings: settings, entitlements: FakeEntitlementProvider(owned: owned))
  }

  private static func library(
    settings: InMemorySettingsStore,
    entitlements: any EntitlementProvider,
  ) throws -> DeckLibrary {
    let premium = try ["premium-a", "premium-b", "premium-c"].map { id in
      try DeckLibraryTests.variant(of: "fixture-deck", id: id, access: DeckLibraryTests.premiumAccess)
    }
    let packs = try [premium[0], FixtureDeckSource.pack("fixture-deck")] + premium[1...]
    return DeckLibrary(source: FixtureDeckSource(packs: packs), choices: settings, entitlements: entitlements)
  }
}
