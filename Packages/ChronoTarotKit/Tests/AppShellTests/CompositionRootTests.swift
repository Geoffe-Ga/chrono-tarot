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
  func `a draw shows up in the journal through the shared store`() async throws {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let root = CompositionRoot(generator: SeededGenerator(seed: 7)) { now }
    await root.journal.load()
    #expect(root.journal.entries.isEmpty)
    await root.draw.draw()
    let revealed = try #require(root.draw.revealed)
    await root.journal.load()
    #expect(root.journal.entries.map(\.cardID) == [revealed.id])
    #expect(root.journal.entries.map(\.drawnAt) == [now])
  }

  @Test
  func `the app opens on Draw with nothing drawn`() {
    let root = CompositionRoot(generator: SeededGenerator(seed: 7)) { Date(timeIntervalSince1970: 0) }
    #expect(root.navigation.selectedArea == .draw)
    #expect(root.draw.revealed == nil)
  }
}
