import DeckLibrary
import DeckStore
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// What Reference does when the active deck changes (FR-DECK-2,
/// docs/adr/0030): the next load reads the new deck, on the page it is on.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ReferenceDeckChangeTests {
  @Test
  func `after a change of deck the next load shows the new one, and an open card stays open`() async throws {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: FakeEntitlementProvider(owned: ["premium-test"]),
    )
    let model = ReferenceModel(library: library, recents: InMemorySettingsStore())
    await model.load()
    let fool = CardPosition.allCases[0]
    model.open(fool)
    let before = try #require(model.detail(for: fool))
    #expect(before.imageURL.pathComponents.contains("development"))
    try await library.choose(deck: "premium-test")
    model.activeDeckChanged()
    #expect(model.status == .loading, "or the load would read nothing")
    await model.load()
    #expect(model.status == .ready)
    #expect(model.path == [.card(fool)])
    let after = try #require(model.detail(for: fool))
    #expect(after.imageURL.pathComponents.contains("premium-test"))
  }

  @Test
  func `a load of the old deck that ends after the change changes nothing`() async throws {
    let library = try GatedBrowsing(succeeding: [true])
    let model = ReferenceModel(library: library, recents: InMemorySettingsStore())
    async let stale: Void = model.load()
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    model.activeDeckChanged()
    await library.release(0)
    await stale
    #expect(model.status == .loading)
    #expect(model.groups.isEmpty)
  }
}
