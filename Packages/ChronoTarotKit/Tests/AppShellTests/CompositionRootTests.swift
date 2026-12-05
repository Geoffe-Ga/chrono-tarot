import DrawFeature
import Foundation
import Journal
import JournalFeature
import TarotCore
import Testing
import TestSupport
@testable import AppShell

@MainActor
struct CompositionRootTests {
  @Test
  func `a draw from the deck source shows up in the journal through the shared store`() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      clock: ImmediateClock(),
    ) { now }
    await root.journal.load()
    #expect(root.journal.entries.isEmpty)
    await root.draw.draw()
    let revealed = try #require(root.draw.revealed)
    #expect(root.draw.deckStatus == .ready(name: "Fixture Deck"))
    await root.journal.load()
    #expect(root.journal.entries.map(\.position) == [revealed.position])
    #expect(root.journal.entries.map(\.drawnAt) == [now])
  }

  @Test
  func `the Draw area waits out the reveal on the injected clock`() async throws {
    let clock = RecordingClock()
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      clock: clock,
    ) { Date(timeIntervalSince1970: 0) }
    await root.draw.draw()
    await root.draw.finishReveal()
    #expect(root.draw.phase == .revealed)
    #expect(await clock.sleeps.count == 1)
  }

  @Test
  func `the app opens on Draw with nothing drawn`() throws {
    let root = try CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource.fixtures("fixture-deck"),
      clock: ImmediateClock(),
    ) { Date(timeIntervalSince1970: 0) }
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.revealed == nil)
  }

  @Test
  func `a source with no deck leaves Draw in its failed state`() async {
    let root = CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: FixtureDeckSource(packs: []),
      clock: ImmediateClock(),
    ) {
      Date(timeIntervalSince1970: 0)
    }
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .failed)
  }
}
