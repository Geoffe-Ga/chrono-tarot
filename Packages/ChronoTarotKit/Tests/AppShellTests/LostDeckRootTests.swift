import DecksFeature
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell
@testable import DrawFeature
@testable import JournalFeature
@testable import ReferenceFeature

/// When the app tells the wearer that the deck they chose is gone, over the
/// provider Release runs on and a scripted store (IAP-4, docs/adr/0039).
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct LostDeckRootTests {
  // MARK: Internal

  @Test
  func `a refund while the app is open is told once, and the wearer's choice is kept`() async throws {
    let store = StoreRoots.store(owned: [StoreRoots.productID])
    let settings = InMemorySettingsStore(choices: [.activeDeck: StoreRoots.premium])
    let root = StoreRoots.root(store, settings: settings)
    let following = try await StoreRoots.follow(root, store)
    await root.draw.loadDeck()
    await root.checkForLostDeck()
    #expect(root.lostDeckShown == nil)

    let key = root.lostDeckKey
    await store.deliver(StoreRoots.productID, isRevoked: true)
    try await waitUntil("the root view checks again") { root.lostDeckKey != key }
    await root.checkForLostDeck()
    let lost = try #require(root.lostDeckShown)
    #expect(lost.name == "Premium Test Deck")
    #expect(lost.inUse == "Development Deck")

    root.lostDeck.acknowledge(lost)
    await root.lostDeck.save()
    await root.checkForLostDeck()
    #expect(root.lostDeckShown == nil)
    #expect(await settings.list(.toldLostDecks) == [StoreRoots.premium])
    #expect(await settings.value(of: .activeDeck) == StoreRoots.premium)
    following.cancel()
  }

  /// The decks are read by nobody at launch but Draw, so a failure meant for
  /// its first read is never used up here (QE-8), and Settings may never be
  /// opened.
  @Test
  func `a deck lost while the app was closed is told once Draw has read its deck, with Settings never opened`() async {
    let store = StoreRoots.store()
    let root = Self.rootThatLostItsDeck(store)
    let key = root.lostDeckKey
    await root.checkForLostDeck()
    #expect(await store.readCount == 0)
    #expect(root.lostDeckShown == nil)
    await root.draw.loadDeck()
    #expect(root.lostDeckKey != key, "the root view's task is keyed on it")
    await root.checkForLostDeck()
    #expect(root.lostDeckShown?.id == StoreRoots.premium)
    #expect(root.decks.status == .loading)
  }

  /// Draw reads its deck for its colours when another page opens first
  /// (docs/adr/0040), so the wearer is told there, not on their next visit
  /// to Draw.
  @Test
  func `a deck lost while the app was closed is told on the Journal, when the app opens there`() async {
    let root = Self.rootThatLostItsDeck(StoreRoots.store())
    root.navigation.selectedArea = .journal
    let key = root.lostDeckKey
    await root.pageChanged()
    #expect(root.lostDeckKey != key, "the root view's task is keyed on it")
    await root.checkForLostDeck()
    #expect(root.lostDeckShown?.id == StoreRoots.premium)
  }

  @Test
  func `the notice waits while a draw is under way and until its card has landed`() async {
    let root = await Self.rootWithNotice()
    root.draw.requestDraw()
    #expect(root.lostDeckShown == nil)
    await root.draw.completeRequestedDraw()
    #expect(!root.draw.isDrawing)
    #expect(root.lostDeckShown == nil, "the card is drawn, and has still to turn over")
    await root.draw.finishReveal()
    #expect(root.draw.phase == .revealed)
    #expect(root.lostDeckShown != nil, "a card that lies face up is no reason to wait")
    for phase in [RevealPhase.morphing, .revealing] {
      root.draw.phase = phase
      #expect(root.lostDeckShown == nil)
    }
    root.draw.phase = .idle
    #expect(root.lostDeckShown != nil)
  }

  @Test
  func `the notice waits for whatever is open over the page, and then shows`() async {
    let root = await Self.rootWithNotice()
    #expect(root.lostDeckShown != nil)
    root.draw.destination = .settings
    #expect(root.lostDeckShown == nil)
    root.draw.destination = nil
    #expect(root.lostDeckShown != nil)
    root.draw.noteEditor = NoteTarget(number: 1, entryID: UUID(), note: nil)
    #expect(root.lostDeckShown == nil)
    root.draw.noteEditor = nil
    root.journal.confirmation = .all(count: 2)
    #expect(root.lostDeckShown == nil)
    root.journal.confirmation = nil
    root.reference.artOpenOn = .group(.major)
    #expect(root.lostDeckShown == nil, "a card's art at full width")
    root.reference.artOpenOn = nil
    root.journal.artOpenOn = .entry(UUID())
    #expect(root.lostDeckShown == nil)
    root.journal.artOpenOn = nil
    #expect(root.lostDeckShown != nil)
  }

  /// The wearer restores in Settings, which the notice waits for.
  @Test
  func `a restore that brings the deck back drops the notice before it is seen`() async {
    let store = StoreRoots.store()
    await store.endSyncs(finding: [StoreRoots.productID])
    let root = Self.rootThatLostItsDeck(store)
    await root.draw.loadDeck()
    await root.checkForLostDeck()
    root.draw.destination = .settings
    await root.decks.load()
    let key = root.lostDeckKey
    root.decks.requestRestore()
    await root.decks.completeRestore()
    #expect(root.lostDeckKey != key)
    await root.checkForLostDeck()
    root.draw.destination = nil
    #expect(root.lostDeckShown == nil)
    #expect(root.decks.activeDeckID == StoreRoots.premium)
  }

  @Test
  func `a check of what is owned that was cut short tells of no loss`() async throws {
    let (root, store) = StoreRoots.launch()
    await root.draw.loadDeck()
    try await store.cutShort { await root.checkForLostDeck() }
    #expect(root.lostDeckShown == nil)
    await root.checkForLostDeck()
    #expect(root.lostDeckShown == nil)
  }

  /// The root view must hold it, or nothing above reaches the screen.
  @Test
  func `the root view shows the notice, checks on every change and saves what was told`() throws {
    let root = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/RootView.swift")
    #expect(root.contains(".modifier(LostDeckAlert(root: root))"))
    let alert = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/AppShell/LostDeckAlert.swift")
    #expect(alert.contains(".task(id: root.lostDeckKey) { await root.checkForLostDeck() }"))
    let covers = ".onChange(of: isShown.wrappedValue, initial: true) { root.draw.noteCovered(isShown.wrappedValue) }"
    #expect(alert.contains(covers), "Draw's scroll hint waits for the notice to close")
    #expect(alert.contains(".task(id: root.lostDeck.changes) { await root.lostDeck.save() }"))
  }

  // MARK: Private

  /// The app of a wearer who chose the premium deck and does not own it.
  private static func rootThatLostItsDeck(_ store: ScriptedStorefront) -> CompositionRoot {
    StoreRoots.root(store, settings: InMemorySettingsStore(choices: [.activeDeck: StoreRoots.premium]))
  }

  /// The same, with the notice ready to show.
  private static func rootWithNotice() async -> CompositionRoot {
    let root = rootThatLostItsDeck(StoreRoots.store())
    await root.draw.loadDeck()
    await root.checkForLostDeck()
    return root
  }
}
