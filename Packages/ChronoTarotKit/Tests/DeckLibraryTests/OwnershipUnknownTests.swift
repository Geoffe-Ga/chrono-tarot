import DeckStore
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// What the library does while the wearer's purchases have never been read
/// to the end (docs/adr/0037): the first check was cancelled, as when a page
/// closes at launch. It guesses at nothing, and the stored choice stays.
@Suite(.timeLimit(.minutes(1)))
struct OwnershipUnknownTests {
  // MARK: Internal

  /// The free deck would be the wrong one, and the wearer would see it.
  @Test
  func `a chosen deck they own is not replaced by the free one, and is active once the check is made`() async throws {
    let settings = InMemorySettingsStore(choices: [.activeDeck: Self.premium])
    let (library, store) = Self.library(settings: settings)
    await #expect(throws: DeckLibraryError.ownershipUnknown(Self.premium)) {
      try await store.cutShort { try await library.activeDeck().manifest.id }
    }
    #expect(await settings.value(of: .activeDeck) == Self.premium)
    #expect(try await library.activeDeck().manifest.id == Self.premium)
  }

  @Test(arguments: [nil, "development", "gone-deck"])
  func `the free deck needs no check, so it is active whatever is unknown`(chosen: String?) async throws {
    var choices: [SettingChoice: String] = [:]
    choices[.activeDeck] = chosen
    let (library, store) = Self.library(settings: InMemorySettingsStore(choices: choices))
    let active = try await store.cutShort { try await library.activeDeck().manifest.id }
    #expect(active == "development")
    let cards = try await store.cutShort { try await library.images(inDeck: "development") }
    #expect(cards.url(.card, at: CardPosition.allCases[40]) != nil, "nor does its art (IAP-7)")
  }

  /// None of them calls the deck locked, or shows its art as if it were.
  @Test
  func `whatever depends on a premium deck says it is unknown, and nothing is chosen`() async throws {
    let settings = InMemorySettingsStore()
    let (library, store) = Self.library(settings: settings)
    let questions: [@Sendable () async throws -> Void] = [
      { _ = try await library.decks() },
      { _ = try await library.lockedDecks() },
      { _ = try await library.images(inDeck: Self.premium) },
      { try await library.choose(deck: Self.premium) },
    ]
    for question in questions {
      await #expect(throws: DeckLibraryError.ownershipUnknown(Self.premium)) {
        try await store.cutShort(question)
      }
    }
    #expect(await settings.value(of: .activeDeck) == nil)
    #expect(try await library.decks().filter(\.isOwned).map(\.id) == ["development", Self.premium])
  }

  // MARK: Private

  private static let premium = "premium-test"

  /// The packs a Debug build bundles, and a store the premium one was bought
  /// from.
  private static func library(settings: InMemorySettingsStore) -> (DeckLibrary, ScriptedStorefront) {
    let store = ScriptedStorefront(owned: ["com.creekmasons.ChronoTarot.deck.premium-test"])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: settings,
      entitlements: StoreKitEntitlementProvider(storefront: store),
    )
    return (library, store)
  }
}
