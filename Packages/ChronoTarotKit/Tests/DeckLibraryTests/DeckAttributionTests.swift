import DeckStore
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// Every deck in the app is credited in its own manifest's words (REL-6).
struct DeckAttributionTests {
  // MARK: Internal

  @Test(arguments: [[], ["premium-test"]])
  func `every deck is credited with its work and its scans' source, owned or not`(owned: Set<String>) async throws {
    let library = Self.library(Repository.developmentDecks, entitlements: FakeEntitlementProvider(owned: owned))
    let credited = try await library.attributions()
    #expect(credited.map(\.id) == ["development", "premium-test"], "in the source's order")
    #expect(credited.map(\.name) == ["Development Deck", "Premium Test Deck"])
    for deck in credited {
      let provenance = try await library.deck(id: deck.id).manifest.provenance
      #expect(deck.work == provenance.work)
      #expect(deck.source == provenance.source)
    }
    #expect(Set(credited.map(\.work)).count == 2, "each deck has its own words")
  }

  @Test
  func `decks that cannot be read are reported, not left out`() async {
    let nowhere = Repository.root.appending(path: "no-such-decks")
    let library = Self.library(nowhere, entitlements: FakeEntitlementProvider())
    await #expect(throws: DeckLibraryError.sourceUnavailable(nowhere)) { try await library.attributions() }
  }

  // MARK: Private

  private static func library(_ root: URL, entitlements: any EntitlementProvider) -> DeckLibrary {
    DeckLibrary(source: BundleDeckSource(roots: [root]), choices: InMemorySettingsStore(), entitlements: entitlements)
  }
}
