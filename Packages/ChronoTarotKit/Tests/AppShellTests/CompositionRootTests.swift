import DeckLibrary
import DecksFeature
import DesignSystem
import DrawFeature
import Foundation
import Journal
import JournalFeature
import ReferenceFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

@MainActor
struct CompositionRootTests {
  // MARK: Internal

  @Test
  func `a draw from the deck source shows up in the journal through the shared store`() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { now }
    await root.journal.load()
    #expect(root.journal.entries.isEmpty)
    await root.draw.draw()
    let revealed = try #require(root.draw.revealed)
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
    await root.journal.load()
    #expect(root.journal.entries.map(\.position) == [revealed.position])
    #expect(root.journal.entries.map(\.drawnAt) == [now])
    #expect(root.journal.entries.map(\.id) == [SequentialIDs.id(1)], "the entry is named by the injected ids")
  }

  @Test
  func `a draw saved while the Journal is selected changes the journal reload key`() async throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    // The swipe to the Journal was reported before the draw was saved.
    root.navigation.selectedArea = .journal
    let before = root.journalReloadKey
    await root.draw.draw()
    #expect(root.journalReloadKey != before, "a saved draw must reload the journal whatever the page (SPEC 6.1)")
    #expect(root.navigation.selectedArea == .journal)
  }

  @Test
  func `a change of page changes the journal reload key`() throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    let onDraw = root.journalReloadKey
    root.navigation.selectedArea = .journal
    #expect(root.journalReloadKey != onDraw, "a change of page still reloads the journal")
  }

  /// The root hands Draw both clocks: the morph waits on `clock` and the
  /// card's turn on `turnClock`, which a Debug launch may hold (re: #134).
  @Test
  func `the Draw area waits out the morph on the clock and the card's turn on the turn clock`() async throws {
    let clock = RecordingClock()
    let turnClock = RecordingClock()
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: clock,
      turnClock: turnClock,
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    await root.draw.draw()
    await root.draw.finishReveal()
    #expect(root.draw.phase == .revealed)
    #expect(await clock.sleeps == [Motion.morph])
    #expect(await turnClock.sleeps == [Motion.reveal])
  }

  @Test
  func `the app opens on Draw with nothing drawn`() throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.revealed == nil)
  }

  /// The root tells Draw whether its page is on screen, so its gradient
  /// rests while another page shows (re: #134). The root view calls this
  /// at launch and on every change of page.
  @Test
  func `the Draw area is told it is on screen only while its page is selected`() throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    for area in [Area.journal, .draw, .reference, .draw] {
      root.navigation.selectedArea = area
      root.notePage()
      #expect(root.draw.isOnScreen == (area == .draw), "on \(area)")
    }
  }

  @Test
  func `a source with no deck leaves Draw in its failed state`() async {
    let root = CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource(packs: []),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) {
      Date(timeIntervalSince1970: 0)
    }
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .failed)
  }

  @Test
  func `the draw service, Draw and the Settings screen share one settings store`() async throws {
    let settings = InMemorySettingsStore()
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
    await root.settings.load()
    root.settings.change(.quickReveal, to: true)
    root.settings.change(.reversals, to: true)
    await root.settings.save()
    #expect(await settings.isOn(.reversals))
    await root.draw.draw()
    #expect(root.draw.phase == .revealed, "Draw reads the quick reveal the Settings screen wrote")
  }

  @Test
  func `the Reference and Draw areas share one deck library, so the packs are read once`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = Self.root(deckSource: source)
    await root.draw.loadDeck()
    root.navigation.selectedArea = .reference
    await root.loadReferenceIfShown()
    #expect(root.reference.status == .ready)
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
    #expect(await source.loads == 1)
  }

  @Test
  func `browsing Reference never writes the journal`() async throws {
    let root = try Self.root(deckSource: FixtureDeckSource.fixtures("fixture-deck"))
    root.navigation.selectedArea = .reference
    await root.loadReferenceIfShown()
    let fool = try #require(CardPosition(rawValue: "major.00"))
    root.reference.open(.major)
    root.reference.open(fool)
    #expect(root.reference.detail(for: fool) != nil)
    await root.journal.load()
    #expect(root.journal.entries.isEmpty, "Reference must never record a reading (FR-REF-7)")
  }

  @Test
  func `the Reference page reads the deck only while it is shown`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let root = Self.root(deckSource: source)
    let onDraw = root.referenceLoadKey
    #expect(!onDraw.isShown)
    await root.loadReferenceIfShown()
    #expect(root.reference.status == .loading)
    #expect(await source.loads == 0, "a page nobody opened must not read the deck")
    root.navigation.selectedArea = .reference
    #expect(root.referenceLoadKey != onDraw)
    #expect(root.referenceLoadKey.isShown)
    await root.loadReferenceIfShown()
    #expect(root.reference.status == .ready)
    #expect(await source.loads == 1)
  }

  @Test
  func `a Retry on Reference changes its load key`() async {
    let root = Self.root(deckSource: FixtureDeckSource(packs: []))
    root.navigation.selectedArea = .reference
    await root.loadReferenceIfShown()
    #expect(root.reference.status == .failed)
    let failed = root.referenceLoadKey
    root.reference.requestRetry()
    #expect(root.referenceLoadKey != failed)
    #expect(root.referenceLoadKey.attempt == 1)
  }

  // MARK: Private

  /// A root over `deckSource`, with every other dependency fixed.
  private static func root(deckSource: any DeckSource) -> CompositionRoot {
    CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: deckSource,
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
    ) { Date(timeIntervalSince1970: 0) }
  }
}
