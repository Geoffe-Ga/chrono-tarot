import DeckLibrary
import DecksFeature
import DeckStore
import DrawFeature
import Foundation
import Journal
import Settings
import Testing
import TestSupport
@testable import AppShell

/// Lookups follow the deck the wearer chose (FR-DECK-2, FR-SYS-2): a card
/// saved in a shortcut under one deck is answered from whichever deck is
/// active when it runs. Every root here is over the fixture deck, which is
/// free, and a premium deck that names and describes the same cards in its
/// own words.
@MainActor
struct LookUpChosenDeckTests {
  // MARK: Internal

  /// The second root is never told of the choice by any screen, as when Siri
  /// starts the app.
  @Test
  func `a saved card is answered from the deck chosen since, at once and after a relaunch`() async throws {
    let settings = InMemorySettingsStore()
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let root = try Self.root(settings: settings, entitlements: entitlements)
    let saved = try #require(await root.lookups.cards(matching: "La Force").first)
    #expect(await Self.answer(for: saved, on: root) == "La Force, upright. Upright meaning for major.08.")

    await Self.choosePremium(in: root)
    #expect(await Self.answer(for: saved, on: root) == "Premium Strength, upright. Premium meaning.")

    let relaunched = try Self.root(settings: settings, entitlements: entitlements)
    #expect(await Self.answer(for: saved, on: relaunched) == "Premium Strength, upright. Premium meaning.")
  }

  /// The second root is never told of the choice, as above.
  @Test
  func `the cards found, searched and suggested are the chosen deck's, at once and after a relaunch`() async throws {
    let settings = InMemorySettingsStore()
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let root = try Self.root(settings: settings, entitlements: entitlements)
    #expect(try await root.lookups.cards(matching: "premium").isEmpty)
    #expect(try await root.lookups.allCards().contains { $0.name == "La Force" })
    await Self.choosePremium(in: root)
    let relaunched = try Self.root(settings: settings, entitlements: entitlements)
    for lookups in [root.lookups, relaunched.lookups] {
      #expect(await lookups.cards(withIDs: ["major.08"]).map(\.name) == ["Premium Strength"])
      #expect(try await lookups.cards(matching: "premium").map(\.id) == ["major.08"])
      #expect(try await lookups.allCards().first { $0.id == "major.08" }?.name == "Premium Strength")
    }
  }

  /// A refund takes the deck away. Its saved cards are in the free deck too.
  @Test
  func `when the chosen deck is no longer owned, its saved cards are answered from the free deck`() async throws {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let root = try Self.root(settings: InMemorySettingsStore(), entitlements: entitlements)
    await Self.choosePremium(in: root)
    let saved = try #require(await root.lookups.cards(matching: "Premium Strength").first)
    await entitlements.setOwned([])
    #expect(await Self.answer(for: saved, on: root) == "La Force, upright. Upright meaning for major.08.")
  }

  /// The app refreshes the phrases' cards each time the key changes. Both
  /// decks here are called "Fixture Deck", so a key on the name would not.
  @Test
  func `a new active deck changes the refresh key, even when the two decks share a name`() async throws {
    let root = try Self.root(
      settings: InMemorySettingsStore(),
      entitlements: FakeEntitlementProvider(owned: [Self.premium]),
      premiumName: "Fixture Deck",
    )
    await root.draw.loadDeck()
    await root.decks.load()
    let before = root.shortcutsKey
    await Self.choosePremium(in: root)
    #expect(root.shortcutsKey != before)
    var named: String?
    root.refreshShortcuts { named = root.shortcutsKey.activeDeckID }
    #expect(named == Self.premium)
    #expect(await root.lookups.cards(withIDs: ["major.08"]).map(\.name) == ["Premium Strength"])
    await root.pageChanged()
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
  }

  // MARK: Private

  private static let premium = "premium-deck"

  /// Chooses the premium deck in the Decks list, as the wearer does.
  private static func choosePremium(in root: CompositionRoot) async {
    await root.decks.load()
    root.decks.requestChoice(of: premium)
    await root.decks.completeChoice()
    #expect(root.decks.activeDeckID == premium)
  }

  /// What the wearer is told about `card`.
  private static func answer(for card: CardEntity, on root: CompositionRoot) async -> String {
    await String(localized: root.lookups.meaning(ofCard: card.id))
  }

  /// The fixture deck again, sold as `name`, with its own words for `major.08`.
  private static func premiumPack(named name: String) throws -> DeckPack {
    let free = try FixtureDeckSource.pack("fixture-deck")
    var manifest = try #require(JSONSerialization.jsonObject(with: free.manifest) as? [String: Any])
    manifest["id"] = premium
    manifest["name"] = name
    manifest["access"] = [
      "kind": "premium",
      "productID": "com.creekmasons.ChronoTarot.deck.premium",
    ]
    manifest["cards"] = ["major.08": ["title": "Premium Strength", "upright": "Premium meaning."]]
    return try DeckPack(
      directory: free.directory.deletingLastPathComponent().appending(path: premium),
      manifest: JSONSerialization.data(withJSONObject: manifest),
      baseText: free.baseText,
      files: free.files,
    )
  }

  private static func root(
    settings: InMemorySettingsStore,
    entitlements: any EntitlementProvider,
    premiumName: String = "Premium Deck",
  ) throws -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource(packs: [FixtureDeckSource.pack("fixture-deck"), premiumPack(named: premiumName)]),
      entitlements: entitlements,
      journal: InMemoryJournalStore(),
      settings: settings,
      clock: ForbiddenClock(),
      turnClock: ForbiddenClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
