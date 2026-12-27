import DeckLibrary
import DeckStore
import Foundation
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import ReferenceFeature

/// Reference shows a deck the wearer does not own by its preview cards alone
/// (FR-REF-8, IAP-8, docs/adr/0035), whichever way they go about it: lists,
/// search, the cards last viewed, a card's detail and Flip.
@MainActor
struct ReferenceLockedDeckTests {
  // MARK: Internal

  /// The issue's example.
  @Test
  func `the locked test deck lists four cards, its preview cards in their order`() async {
    let model = await Self.loaded()
    #expect(model.lockedDeckRows == [ReferenceLockedDeck(id: Self.premium, name: "Premium Test Deck", count: 4)])
    let rows = model.rows(inLockedDeck: Self.premium)
    #expect(rows.map(\.position.rawValue) == ["major.04", "major.05", "cups.01", "swords.01"])
    #expect(rows.allSatisfy { $0.thumbnailURL.pathComponents.contains(Self.premium) })
    #expect(model.name(ofLockedDeck: Self.premium) == "Premium Test Deck")
  }

  @Test
  func `only a preview card of a locked deck has a detail, or opens`() async {
    let model = await Self.loaded()
    model.open(lockedDeck: Self.premium)
    let previews = Set(model.rows(inLockedDeck: Self.premium).map(\.position))
    for position in CardPosition.allCases {
      #expect((model.detail(for: position, inLockedDeck: Self.premium) != nil) == previews.contains(position))
      model.open(position, inLockedDeck: Self.premium)
      #expect(model.path.contains(.previewCard(position, deck: Self.premium)) == previews.contains(position))
    }
    #expect(model.path.count == 5)
  }

  @Test
  func `a preview card opens upright, and Flip turns its page alone`() async throws {
    let model = await Self.loaded()
    let emperor = try #require(CardPosition(rawValue: "major.04"))
    let route = ReferenceRoute.previewCard(emperor, deck: Self.premium)
    model.open(emperor)
    model.open(emperor, inLockedDeck: Self.premium)
    let opened = try #require(model.detail(for: emperor, inLockedDeck: Self.premium))
    #expect(opened.orientation == .upright)
    #expect(opened.groupName == "Major Arcana")
    #expect(opened.imageURL.pathComponents.suffix(3) == [Self.premium, "cards", "major.04.heic"])
    model.flip(route)
    #expect(model.detail(for: emperor, inLockedDeck: Self.premium)?.orientation == .reversed)
    #expect(model.detail(for: emperor)?.orientation == .upright, "the active deck's card did not turn")
    model.path.removeLast()
    model.open(emperor, inLockedDeck: Self.premium)
    #expect(model.orientation(of: route) == .upright, "a page opens upright again")
  }

  @Test
  func `groups, search and recent cards show the deck in use, never a locked one`() async throws {
    let model = await Self.loaded()
    for raw in ["major.04", "wands.02"] {
      try model.open(#require(CardPosition(rawValue: raw)))
    }
    model.query = "placeholder"
    let urls = CardGroup.allCases.flatMap(model.rows(in:)).map(\.thumbnailURL)
      + model.results.map(\.thumbnailURL) + model.recentRows.map(\.thumbnailURL)
    #expect(model.results.count == 78)
    #expect(model.recentRows.count == 2)
    #expect(urls.allSatisfy { $0.pathComponents.contains("development") })
  }

  @Test
  func `viewing a preview card adds nothing to the recent cards`() async throws {
    let store = InMemorySettingsStore()
    let model = await Self.loaded(recents: store)
    let emperor = try #require(CardPosition(rawValue: "major.04"))
    model.open(emperor, inLockedDeck: Self.premium)
    await model.saveRecents()
    #expect(model.recentRows.isEmpty)
    #expect(await store.list(.recentCards).isEmpty)
  }

  @Test
  func `a deck bought while its preview is open leaves the list and the path`() async throws {
    let entitlements = FakeEntitlementProvider()
    let model = await Self.loaded(entitlements)
    let emperor = try #require(CardPosition(rawValue: "major.04"))
    model.open(.wands)
    model.open(lockedDeck: Self.premium)
    model.open(emperor, inLockedDeck: Self.premium)
    #expect(model.path.count == 3)
    await entitlements.setOwned([Self.premium])
    await model.load()
    #expect(model.lockedDeckRows.isEmpty)
    #expect(model.path == [.group(.wands)])
    #expect(model.rows(inLockedDeck: Self.premium).isEmpty)
    #expect(model.name(ofLockedDeck: Self.premium) == nil)
    model.open(lockedDeck: Self.premium)
    #expect(model.path == [.group(.wands)], "an owned deck has no preview to open")
  }

  /// ADR-0030 has the free deck take over. Reference must not go on showing
  /// the lost deck's art until it has read the free one.
  @Test
  func `when the active deck is lost, its cards go at once and the free deck's come in`() async {
    let entitlements = FakeEntitlementProvider(owned: [Self.premium])
    let model = ReferenceModel(
      library: Self.library(entitlements, choices: InMemorySettingsStore(choices: [.activeDeck: Self.premium])),
      recents: InMemorySettingsStore(),
    )
    await model.load()
    let fool = CardPosition.allCases[0]
    model.open(fool)
    #expect(model.detail(for: fool)?.imageURL.pathComponents.contains(Self.premium) == true)
    await entitlements.setOwned([])
    model.activeDeckChanged()
    #expect(model.detail(for: fool) == nil)
    #expect(model.rows(in: .major).isEmpty)
    await model.load()
    #expect(model.detail(for: fool)?.imageURL.pathComponents.contains("development") == true)
    #expect(model.lockedDeckRows.map(\.id) == [Self.premium])
  }

  /// If the deck is lost between Reference reading which deck is active and
  /// reading its images, the images name the preview cards alone, and no
  /// other card is listed, found or opened.
  @Test
  func `a card whose art is withheld is on no list, in no search and has no detail`() async throws {
    let library = Self.library(FakeEntitlementProvider())
    let locked = try await library.deck(id: Self.premium)
    let model = ReferenceModel(
      library: LostDeckBrowsing(library: library, lost: locked),
      recents: InMemorySettingsStore(),
    )
    await model.load()
    #expect(CardGroup.allCases.flatMap(model.rows(in:)).map(\.position.rawValue)
      == ["major.04", "major.05", "cups.01", "swords.01"])
    let previews = Set(locked.manifest.previewCards)
    for position in CardPosition.allCases {
      model.open(position)
      #expect((model.detail(for: position) != nil) == previews.contains(position))
    }
    #expect(model.recentRows.allSatisfy { previews.contains($0.position) })
    model.query = "placeholder"
    #expect(Set(model.results.map(\.position)) == previews)
  }

  @Test
  func `previews that cannot be read leave the groups as they are`() async throws {
    let library = Self.library(FakeEntitlementProvider())
    let model = try await ReferenceModel(
      library: LostDeckBrowsing(library: library, lost: library.defaultDeck(), hidesPreviews: true),
      recents: InMemorySettingsStore(),
    )
    await model.load()
    #expect(model.status == .ready)
    #expect(model.groups.count == 5)
    #expect(model.lockedDeckRows.isEmpty)
  }

  @Test
  func `the locked decks' section, list and card lay out, and with no such deck there is no section`() async throws {
    let model = await Self.loaded()
    let view = ReferenceView(model: model)
    let emperor = try #require(CardPosition(rawValue: "major.04"))
    let fool = CardPosition.allCases[0]
    _ = view.groupsPage
    _ = view.destination(for: .lockedDeck(Self.premium))
    _ = view.destination(for: .previewCard(emperor, deck: Self.premium))
    _ = view.destination(for: .previewCard(fool, deck: Self.premium))
    let section = ReferenceLockedDecksSection(decks: model.lockedDeckRows) { model.open(lockedDeck: $0) }
    #expect(try #require(Rendered.size(of: section, width: 160)).height > 0)
    #expect(Rendered.size(of: ReferenceLockedDecksSection(decks: []) { model.open(lockedDeck: $0) }) == nil)
    #expect(model.lockedDeckRows.map(\.identifier) == ["reference.locked.premium-test"])
  }

  // MARK: Private

  private static let premium = "premium-test"

  private static func library(
    _ entitlements: FakeEntitlementProvider,
    choices: InMemorySettingsStore = InMemorySettingsStore(),
  ) -> DeckLibrary {
    DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: choices,
      entitlements: entitlements,
    )
  }

  /// A model over the packs a Debug build bundles, loaded.
  private static func loaded(
    _ entitlements: FakeEntitlementProvider = FakeEntitlementProvider(),
    recents: InMemorySettingsStore = InMemorySettingsStore(),
  ) async -> ReferenceModel {
    let model = ReferenceModel(library: library(entitlements), recents: recents)
    await model.load()
    return model
  }
}
