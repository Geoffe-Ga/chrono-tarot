import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary
@testable import DrawFeature

/// How the Draw model loads its deck after a failure (FR-DRAW-8, #100): a
/// tap never retries, entering Draw again does, and a cancelled load is not
/// a failure.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DrawModelDeckLoadingTests {
  @Test
  func `a deck that failed to load cannot be drawn from, and a tap does not reload it`() async {
    let source = ScriptedDeckSource(.failing(Int.max, then: []))
    let model = DrawModels.over(source)
    #expect(model.canDraw, "a deck still loading can be drawn from: the draw waits for it")
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    #expect(!model.canDraw)
    model.requestDraw()
    #expect(!model.isDrawing, "a request with no deck should be refused, not queued")
    await model.draw()
    #expect(await source.reads == 1, "a tap is never a silent retry; only Retry or entering Draw again reloads")
    #expect(model.deckStatus == .failed)
  }

  @Test
  func `entering Draw again reloads a deck that failed, and a success clears the failure`() async throws {
    let source = try ScriptedDeckSource(.failing(1, then: [FixtureDeckSource.pack("fixture-deck")]))
    let model = DrawModels.over(source)
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    // The view's `.task` calls loadDeck() again each time Draw reappears.
    await model.loadDeck()
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(model.canDraw)
    #expect(await source.reads == 2)
  }

  @Test
  func `a load cancelled while the deck is fetched is not a failure`() async throws {
    let source = ScriptedDeckSource(.waitingForCancellation)
    let model = DrawModels.over(source)
    do {
      // Leaving this scope cancels the load, as SwiftUI cancels the view's
      // `.task` when Draw disappears mid-load.
      async let _: Void = model.loadDeck()
      try await waitUntil("the deck has been read") { await source.reads >= 1 }
    }
    #expect(model.deckStatus == .loading, "a cancelled load should leave the deck loading, not failed")
    #expect(model.canDraw)
  }

  @Test
  func `a Retry reloads a deck that failed, and the wearer can draw without relaunching`() async throws {
    let source = try ScriptedDeckSource(.failing(1, then: [FixtureDeckSource.pack("fixture-deck")]))
    let log = AnnouncementLog()
    let model = DrawModels.over(source, log: log)
    await model.loadDeck()
    #expect(model.deckStatus == .failed)

    model.requestRetry()
    #expect(model.isRetrying, "Retry should show that it is working")
    #expect(model.deckLoadAttempt == 1, "Retry should restart the view's load task")
    // The view's `.task(id: model.deckLoadAttempt)` runs this when the
    // attempt changes.
    await model.loadDeck()

    #expect(!model.isRetrying)
    #expect(model.deckStatus == .ready(name: "Fixture Deck"))
    #expect(model.canDraw)
    #expect(await source.reads == 2)
    #expect(log.posted.isEmpty, "a Retry that works needs no announcement: the Draw screen returns")
    await model.draw()
    #expect(model.revealed?.position.rawValue == "wands.09", "the injected seed-7 generator chooses the card")
  }

  @Test
  func `a Retry that fails again stays failed, is announced, and can be tried again`() async {
    let source = ScriptedDeckSource(.failing(Int.max, then: []))
    let log = AnnouncementLog()
    let model = DrawModels.over(source, log: log)
    await model.loadDeck()
    model.requestRetry()
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    #expect(!model.isRetrying, "a failed Retry should enable Retry again")
    #expect(model.revealed == nil)
    #expect(log.posted == [.retryFailed])
    model.requestRetry()
    #expect(model.deckLoadAttempt == 2, "Retry should be available again after a failed Retry")
  }

  @Test
  func `a second Retry while one is running is ignored, so the deck is fetched once`() async {
    let source = ScriptedDeckSource(.failing(Int.max, then: []))
    let model = DrawModels.over(source)
    await model.loadDeck()
    model.requestRetry()
    model.requestRetry()
    #expect(model.deckLoadAttempt == 1, "a double tap of Retry should start one reload")
    await model.loadDeck()
    #expect(await source.reads == 2)
  }

  @Test
  func `a Retry does nothing unless the deck has failed`() async throws {
    let model = try DrawModels.fixture()
    model.requestRetry()
    #expect(!model.isRetrying, "a deck still loading has nothing to retry")
    #expect(model.deckLoadAttempt == 0)
    await model.loadDeck()
    model.requestRetry()
    #expect(!model.isRetrying, "a loaded deck has nothing to retry")
    #expect(model.deckLoadAttempt == 0)
  }

  @Test
  func `a failure when Draw reappears is not announced: only a failed Retry is`() async {
    let log = AnnouncementLog()
    let model = DrawModels.failing(log: log)
    await model.loadDeck()
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    #expect(log.posted.isEmpty)
  }

  @Test
  func `a Retry cancelled because Draw disappeared stays failed and can be tried again`() async throws {
    let source = ScriptedDeckSource(.failingOnceThenWaitingForCancellation)
    let log = AnnouncementLog()
    let model = DrawModels.over(source, log: log)
    await model.loadDeck()
    model.requestRetry()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadDeck() }
      try await waitUntil("the deck has been read twice") { await source.reads >= 2 }
      // As SwiftUI cancels the view's task when Draw disappears mid-Retry.
      group.cancelAll()
    }
    #expect(model.deckStatus == .failed, "a cancelled Retry should leave the deck failed, not loading")
    #expect(!model.isRetrying, "a cancelled Retry must not leave Retry disabled")
    #expect(log.posted.isEmpty, "a cancelled Retry did not fail, so nothing is announced")
  }

  @Test
  func `a Retry tapped while a reappearance load runs stays disabled until the Retry itself ends`() async throws {
    let source = ScriptedDeckSource(.failingOnceThenWaitingForCancellation)
    let library = DeckLibrary(source: source)
    let model = DrawModels.serving(DrawModels.service(over: library))
    await model.loadDeck()
    #expect(model.deckStatus == .failed)
    // Each load is a call of its own, so it alone can be cancelled, as SwiftUI
    // cancels the reappearance load when Retry changes the task's id.
    let reappearance = Call { await model.loadDeck() }
    try await waitUntil("the deck has been read twice") { await source.reads >= 2 }
    model.requestRetry()
    #expect(model.isRetrying)
    let retry = Call { await model.loadDeck() }
    try await waitUntil("the Retry waits for the load running") { await library.waitingCount == 1 }
    reappearance.cancel()
    try await reappearance.value("the reappearance load ends")
    // The reappearance load has ended; the Retry is now reading the deck.
    try await waitUntil("the deck has been read three times") { await source.reads >= 3 }
    #expect(model.isRetrying, "the Retry is still loading, so Retry must stay disabled")
    model.requestRetry()
    #expect(model.deckLoadAttempt == 1, "a second tap while the Retry runs should be ignored")
    retry.cancel()
    try await retry.value("the Retry ends")
    #expect(!model.isRetrying, "the Retry ended, cancelled, so Retry is enabled again")
  }
}
