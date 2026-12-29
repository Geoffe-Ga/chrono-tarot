import DeckStore
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// When the library asks the store what the wearer has bought: only for a
/// question the answer can change (NFR-2, docs/performance.md). Asking is
/// most of the time a draw spends choosing its card.
struct OwnershipAskedTests {
  // MARK: Internal

  /// So the free deck is active, with all its art, even while what they own
  /// is unknown (IAP-7, docs/adr/0037).
  @Test(arguments: [nil, "development", "gone-deck"])
  func `the store is not asked for the free deck, its art or choosing it`(chosen: String?) async throws {
    var choices: [SettingChoice: String] = [:]
    choices[.activeDeck] = chosen
    let (library, store) = Self.library(choices: choices)
    #expect(try await library.activeDeck().manifest.id == "development")
    #expect(try await library.activeDeckWithImages().deck.manifest.id == "development")
    let images = try await library.images(inDeck: "development")
    #expect(CardPosition.allCases.allSatisfy { images.url(.card, at: $0) != nil })
    try await library.choose(deck: "development")
    #expect(await store.readCount == 0)
  }

  /// So a refund applies from the next draw (docs/adr/0030).
  @Test
  func `the store is asked every time for a deck that is sold`() async throws {
    let (library, store) = Self.library(choices: [.activeDeck: Self.premium])
    #expect(try await library.activeDeck().manifest.id == Self.premium)
    #expect(try await library.activeDeckWithImages().deck.manifest.id == Self.premium)
    _ = try await library.images(inDeck: Self.premium)
    try await library.choose(deck: Self.premium)
    #expect(await store.readCount == 4)
  }

  // MARK: Private

  private static let premium = "premium-test"

  /// The packs a Debug build bundles, and a store the premium one was bought
  /// from.
  private static func library(choices: [SettingChoice: String]) -> (DeckLibrary, ScriptedStorefront) {
    let store = ScriptedStorefront(owned: ["com.creekmasons.ChronoTarot.deck.premium-test"])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(choices: choices),
      entitlements: StoreKitEntitlementProvider(storefront: store),
    )
    return (library, store)
  }
}
