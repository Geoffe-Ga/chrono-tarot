import DecksFeature
import DesignSystem
import DrawFeature
import Foundation
import Journal
import JournalFeature
import Settings
import TarotCore
import Testing
import TestSupport
@testable import AppShell

@MainActor
struct CompositionRootTests {
  @Test
  func `a draw from the deck source shows up in the journal through the shared store`() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    // The app's store, in memory (docs/SPEC.md 9.3, QE-7).
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: SwiftDataJournalStore.inMemory(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { now },
    )
    await root.journal.load()
    #expect(root.journal.entries.isEmpty)
    await root.draw.draw()
    let revealed = try #require(root.draw.revealed)
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
    await root.journal.load()
    #expect(root.journal.entries.map(\.position) == [revealed.position])
    #expect(root.journal.entries.map(\.drawnAt) == [now])
    #expect(root.journal.entries.map(\.timeZoneID) == ["GMT"], "the entry records the injected zone")
    #expect(root.journal.entries.map(\.deckName) == ["Fixture Deck"])
    #expect(root.journal.entries.map(\.id) == [SequentialIDs.id(1)], "the entry is named by the injected ids")
  }

  @Test
  func `a draw saved while the Journal is selected changes the journal reload key`() async throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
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
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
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
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: clock,
      turnClock: turnClock,
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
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
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.revealed == nil)
  }

  /// The root tells Draw whether its page is on screen, so its gradient
  /// rests while another page shows (re: #134). The root view calls
  /// `pageChanged()` at launch and on every change of page.
  @Test
  func `the Draw area is told it is on screen only while its page is selected`() async throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
    for area in [Area.journal, .draw, .reference, .draw] {
      root.navigation.selectedArea = area
      await root.pageChanged()
      #expect(root.draw.isOnScreen == (area == .draw), "on \(area)")
    }
  }

  @Test
  func `a source with no deck leaves Draw in its failed state`() async {
    let root = CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource(packs: []),
      journal: InMemoryJournalStore(),
      settings: InMemorySettingsStore(),
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .failed)
  }

  @Test
  func `the draw service, Draw and the Settings screen share one settings store`() async throws {
    let settings = InMemorySettingsStore()
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      journal: InMemoryJournalStore(),
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
    await root.settings.load()
    root.settings.change(.quickReveal, to: true)
    root.settings.change(.reversals, to: true)
    await root.settings.save()
    #expect(await settings.isOn(.reversals))
    await root.draw.draw()
    #expect(root.draw.phase == .revealed, "Draw reads the quick reveal the Settings screen wrote")
  }
}
