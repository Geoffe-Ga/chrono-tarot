import Journal
import Settings
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DrawFeature

// MARK: - DrawModelTests

@MainActor
struct DrawModelTests {
  // MARK: Internal

  @Test
  func `nothing is revealed before the first draw and the deck is not yet loaded`() throws {
    let model = try DrawModels.fixture()
    #expect(model.revealed == nil)
    #expect(model.revealedTitle == nil)
    #expect(model.saveStatus == .notDrawn)
    #expect(model.deckStatus == .loading)
    #expect(!model.isDrawing)
  }

  @Test
  func `loading the deck names it`() async throws {
    let model = try DrawModels.fixture()
    await model.loadDeck()
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
  }

  @Test
  func `the deck is read from its source once, however often the model loads or draws`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let model = DrawModels.over(source)
    await model.loadDeck()
    await model.loadDeck()
    await model.draw()
    #expect(await source.loads == 1)
  }

  @Test
  func `a deck that fails to load is a state, and a draw then reveals nothing`() async {
    let journal = InMemoryJournalStore()
    let model = DrawModels.failing(journal: journal)
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    await model.draw()
    #expect(model.revealed == nil)
    #expect(model.saveStatus == .notDrawn)
    #expect(!model.isDrawing)
    #expect(await journal.entries().isEmpty)
  }

  @Test
  func `a draw before the deck has loaded loads it, names it, and appends the card to the journal`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.draw()
    let revealed = try #require(model.revealed)
    let title = try #require(model.revealedTitle)
    #expect(title == revealed.name)
    #expect(await journal.entries() == [JournalEntry(
      id: SequentialIDs.id(1),
      position: revealed.position,
      orientation: .upright,
      cardTitle: title,
      drawnAt: DrawModels.now,
    )])
    #expect(model.saveStatus == .saved)
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(!model.isDrawing)
  }

  @Test
  func `the injected generator chooses the card from the whole deck`() async throws {
    let model = try DrawModels.fixture()
    var drawn: [String] = []
    for _ in 0 ..< 5 {
      await model.draw()
      drawn.append(model.revealed?.position.rawValue ?? "none")
      // The next draw waits for this card to finish turning over (FR-DRAW-7).
      await model.finishReveal()
    }
    #expect(drawn == Self.seedSevenDraws)
  }

  @Test
  func `when the journal cannot save the card stays revealed and is marked not saved`() async throws {
    let model = try DrawModels.fixture(journal: FailingJournalStore())
    await model.draw()
    let revealed = try #require(model.revealed)
    #expect(revealed.position.rawValue == Self.seedSevenDraws[0])
    #expect(model.saveStatus == .notSaved)
    #expect(!model.isDrawing)
  }

  @Test
  func `a card that was not saved is announced to VoiceOver, every time`() async throws {
    let log = AnnouncementLog()
    let model = try DrawModels.fixture(journal: FailingJournalStore(), log: log)
    await model.draw()
    // The next draw waits for this card to finish turning over (FR-DRAW-7).
    await model.finishReveal()
    await model.draw()
    #expect(log.posted == [.notSaved, .notSaved], "each failed save should be announced, not only the first")
  }

  @Test
  func `a later draw that is saved clears the not-saved notice`() async throws {
    let log = AnnouncementLog()
    let model = try DrawModels.fixture(journal: RecoveringJournalStore(failures: 1), log: log)
    await model.draw()
    #expect(model.saveStatus == .notSaved)
    await model.finishReveal()
    await model.draw()
    #expect(model.saveStatus == .saved, "a draw that reaches the journal should clear the notice")
    #expect(log.posted == [.notSaved], "a saved draw announces nothing")
  }

  @Test
  func `a model built without an announcer still reports a failed save`() async throws {
    let source = try FixtureDeckSource.fixtures("fixture-deck")
    let service = DrawModels.service(over: source, journal: FailingJournalStore())
    let model = DrawModel(service: service, settings: InMemorySettingsStore(), clock: ImmediateClock())
    await model.draw()
    #expect(model.saveStatus == .notSaved)
  }

  @Test
  func `a second request while a draw is in progress is ignored`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    model.requestDraw()
    model.requestDraw()
    #expect(model.isDrawing)
    await model.completeRequestedDraw()
    await model.completeRequestedDraw()
    #expect(await journal.entries().count == 1)
  }

  @Test
  func `a second draw while the first is still in the service is ignored`() async throws {
    let service = try await GatedDrawService(deck: FixtureDeckSource.deck("fixture-deck"))
    let model = DrawModel(service: service, settings: InMemorySettingsStore(), clock: ImmediateClock())
    async let first: Void = model.draw()
    while await !service.isHeld {
      await Task.yield()
    }
    await model.draw()
    model.requestDraw()
    await model.completeRequestedDraw()
    #expect(model.isDrawing, "the first draw is still in progress")
    await service.release()
    await first
    #expect(await service.draws == 1, "a second activation in progress must be ignored (FR-DRAW-7)")
    #expect(!model.isDrawing)
    #expect(model.saveStatus == .saved)
  }

  @Test
  func `a draw whose task is cancelled while it is in the service still finishes, and Draw works again`() async throws {
    let service = try await GatedDrawService(deck: FixtureDeckSource.deck("fixture-deck"))
    let model = DrawModel(service: service, settings: InMemorySettingsStore(), clock: ImmediateClock())
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.draw() }
      while await !service.isHeld {
        await Task.yield()
      }
      // As SwiftUI cancels the view's task when Draw disappears mid-draw.
      group.cancelAll()
      await service.release()
    }
    #expect(!model.isDrawing, "a cancelled draw must not leave Draw locked")
    #expect(model.revealed != nil, "the service drew and saved the card, so it is shown")
    model.tapCard()
    await model.draw()
    #expect(await service.draws == 2)
    #expect(!model.isDrawing)
  }

  @Test
  func `a draw cancelled while the deck loads is not a failure`() async {
    let source = ScriptedDeckSource(.waitingForCancellation)
    let model = DrawModels.over(source)
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.draw() }
      while await source.reads < 1 {
        await Task.yield()
      }
      group.cancelAll()
    }
    #expect(model.deckStatus == .loading, "a cancelled load should leave the deck loading, not failed")
    #expect(model.revealed == nil)
    #expect(!model.isDrawing)
    #expect(model.canDraw)
  }

  @Test
  func `completing with no request draws nothing`() async throws {
    let journal = InMemoryJournalStore()
    let model = try DrawModels.fixture(journal: journal)
    await model.completeRequestedDraw()
    #expect(model.revealed == nil)
    #expect(await journal.entries().isEmpty)
  }

  @Test
  func `the draw view lays out every state of its model`() async throws {
    let unsaved = try DrawModels.fixture(journal: FailingJournalStore())
    _ = DrawView(model: unsaved) { EmptyView() }.body
    await unsaved.draw()
    _ = DrawView(model: unsaved) { EmptyView() }.body
    let saved = try DrawModels.fixture()
    await saved.draw()
    _ = DrawView(model: saved) { EmptyView() }.body
    let failed = DrawModels.failing()
    await failed.loadDeck()
    _ = DrawView(model: failed) { EmptyView() }.body
    let retrying = DrawModels.failing()
    await retrying.loadDeck()
    retrying.requestRetry()
    _ = DrawView(model: retrying) { EmptyView() }.body
    for failure in [DeckFailedScreen(isRetrying: false), DeckFailedScreen(isRetrying: true)] {
      _ = DeckFailedView(screen: failure, answersDoubleTap: !failure.isRetrying, retry: failed.requestRetry).body
    }
    #expect(unsaved.saveStatus == .notSaved)
    #expect(saved.saveStatus == .saved)
    #expect(failed.deckStatus == .failed)
    #expect(retrying.isRetrying)
  }

  // MARK: Private

  /// What seed 7 draws from the 78-card fixture pack, five times in a row.
  private static let seedSevenDraws = ["wands.09", "major.01", "pentacles.07", "cups.10", "wands.14"]
}
