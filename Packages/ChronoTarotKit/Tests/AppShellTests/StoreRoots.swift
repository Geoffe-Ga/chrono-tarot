import DeckLibrary
import DecksFeature
import DeckStore
import Foundation
import Journal
import Settings
import TestSupport
@testable import AppShell

/// The app's root over the provider Release runs on and a scripted store
/// (docs/adr/0037), and what the tests of it do again and again.
@MainActor
enum StoreRoots {
  static let premium = "premium-test"
  static let productID = "com.creekmasons.ChronoTarot.deck.premium-test"

  static func store(owned: [String] = []) -> ScriptedStorefront {
    ScriptedStorefront(owned: owned, prices: [productID: "2,99 €"])
  }

  static func root(
    _ store: ScriptedStorefront,
    settings: InMemorySettingsStore = InMemorySettingsStore(),
    journal: InMemoryJournalStore = InMemoryJournalStore(),
  ) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: BundleDeckSource(roots: [Repository.developmentDecks]),
      entitlements: StoreKitEntitlementProvider(storefront: store),
      journal: journal,
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }

  /// The app as it starts for a wearer who bought the premium deck and chose
  /// it, before anything has been read.
  static func launch(
    journal: InMemoryJournalStore = InMemoryJournalStore(),
  ) -> (root: CompositionRoot, store: ScriptedStorefront) {
    let store = store(owned: [productID])
    let settings = InMemorySettingsStore(choices: [.activeDeck: premium])
    return (root(store, settings: settings, journal: journal), store)
  }

  /// Runs what the root view runs for as long as the app is open, once it is
  /// listening to the store.
  static func follow(_ root: CompositionRoot, _ store: ScriptedStorefront) async throws -> Call<Void> {
    let following = Call { await root.followEntitlements() }
    try await waitUntil("the app listens to the store") { await store.followerCount == 1 }
    return following
  }

  static func openPage(in root: CompositionRoot) async {
    await root.decks.load()
    root.decks.open(premium)
    await root.decks.loadPage()
  }

  static func offer(in root: CompositionRoot) -> DeckOffer? {
    guard case let .ready(_, offer) = root.decks.page else {
      return nil
    }

    return offer
  }
}
