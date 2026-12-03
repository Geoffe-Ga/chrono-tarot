import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

// MARK: - DrawModelTests

@MainActor
struct DrawModelTests {
  // MARK: Internal

  @Test
  func `nothing is revealed before the first draw`() {
    let model = makeModel(journal: InMemoryJournalStore())
    #expect(model.revealed == nil)
    #expect(model.saveStatus == .notDrawn)
    #expect(!model.isDrawing)
  }

  @Test
  func `a draw appends the drawn card to the journal`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    await model.draw()
    let revealed = try #require(model.revealed)
    let entries = try await journal.entries()
    #expect(entries == [JournalEntry(cardID: revealed.id, cardTitle: revealed.title, drawnAt: Self.now)])
    #expect(model.saveStatus == .saved)
    #expect(!model.isDrawing)
  }

  @Test
  func `the injected generator chooses the card`() async {
    let model = makeModel(journal: InMemoryJournalStore())
    var drawn: [String] = []
    for _ in 0 ..< 5 {
      await model.draw()
      drawn.append(model.revealed?.id.rawValue ?? "none")
    }
    #expect(drawn == ["major.01", "major.00", "major.02", "major.01", "major.01"])
  }

  @Test
  func `when the journal cannot save the card stays revealed and is marked not saved`() async throws {
    let model = makeModel(journal: FailingJournalStore())
    await model.draw()
    let revealed = try #require(model.revealed)
    #expect(Deck.stub.cards.contains(revealed))
    #expect(model.saveStatus == .notSaved)
    #expect(!model.isDrawing)
  }

  @Test
  func `a second request while a draw is in progress is ignored`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    model.requestDraw()
    model.requestDraw()
    #expect(model.isDrawing)
    await model.completeRequestedDraw()
    await model.completeRequestedDraw()
    #expect(try await journal.entries().count == 1)
  }

  @Test
  func `completing with no request draws nothing`() async throws {
    let journal: any JournalStore = InMemoryJournalStore()
    let model = makeModel(journal: journal)
    await model.completeRequestedDraw()
    #expect(model.revealed == nil)
    #expect(try await journal.entries().isEmpty)
  }

  @Test
  func `the draw view lays out every state of its model`() async {
    let unsaved = makeModel(journal: FailingJournalStore())
    _ = DrawView(model: unsaved).body
    await unsaved.draw()
    _ = DrawView(model: unsaved).body
    let saved = makeModel(journal: InMemoryJournalStore())
    await saved.draw()
    _ = DrawView(model: saved).body
    #expect(unsaved.saveStatus == .notSaved)
    #expect(saved.saveStatus == .saved)
  }

  // MARK: Private

  private static let now = Date(timeIntervalSince1970: 1_800_000_000)

  private func makeModel(journal: any JournalStore) -> DrawModel {
    DrawModel(deck: .stub, journal: journal, generator: SeededGenerator(seed: 7)) { Self.now }
  }
}
