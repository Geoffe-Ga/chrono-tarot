import DeckLibrary
import Settings
import Testing
import TestSupport
@testable import ReferenceFeature

/// Reference's deck load: a failure and its Retry, and the loads that must
/// change nothing, because the deck is read, or the load was cancelled or
/// overtaken (ARCH-8, ARCH-9).
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ReferenceLoadTests {
  @Test
  func `a load after a failure shows loading while it reads, not the old failure`() async throws {
    let browsing = try GatedBrowsing(succeeding: [false, true])
    let model = ReferenceModel(library: browsing, recents: InMemorySettingsStore())
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      try await waitUntil("a request is held") { await browsing.heldCount >= 1 }
      await browsing.release(0)
    }
    #expect(model.status == .failed)
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      try await waitUntil("a request is held") { await browsing.heldCount >= 1 }
      #expect(model.status == .loading, "swiping back to a failed Reference reads the deck again, and says so")
      await browsing.release(1)
    }
    #expect(model.status == .ready)
  }

  @Test
  func `a deck that fails to load shows the failure`() async throws {
    let model = try ReferenceModel(
      library: DeckLibrary(source: FixtureDeckSource.fixtures("invalid-blank-title")),
      recents: InMemorySettingsStore(),
    )
    await model.load()
    #expect(model.status == .failed)
    #expect(model.groups.isEmpty)
  }

  @Test
  func `a Retry after a failure loads the deck`() async throws {
    let source = try FailFirstDeckSource()
    let model = ReferenceModel(library: DeckLibrary(source: source), recents: InMemorySettingsStore())
    await model.load()
    #expect(model.status == .failed)
    let attempt = model.loadAttempt
    model.requestRetry()
    #expect(model.status == .loading)
    #expect(model.loadAttempt == attempt + 1, "Retry changes the attempt the load task is keyed on")
    await model.load()
    #expect(model.status == .ready)
    #expect(model.groups.count == 5)
    #expect(await source.reads == 2)
  }

  @Test
  func `a Retry does nothing unless the deck failed`() async throws {
    let model = try ReferenceModels.fixture()
    model.requestRetry()
    #expect(model.loadAttempt == 0)
    await model.load()
    model.requestRetry()
    #expect(model.loadAttempt == 0)
    #expect(model.status == .ready)
  }

  @Test
  func `a second load once ready reads nothing`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let browsing = CountingBrowsing(library: DeckLibrary(source: source))
    let model = ReferenceModel(library: browsing, recents: InMemorySettingsStore())
    await model.load()
    await model.load()
    #expect(model.status == .ready)
    #expect(await browsing.requests == 1)
    #expect(await source.loads == 1)
  }

  @Test
  func `a cancelled load changes nothing`() async throws {
    let browsing = try GatedBrowsing(succeeding: [true])
    let model = ReferenceModel(library: browsing, recents: InMemorySettingsStore())
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      try await waitUntil("a request is held") { await browsing.heldCount >= 1 }
      group.cancelAll()
      await browsing.release(0)
    }
    #expect(model.status == .loading)
    #expect(model.groups.isEmpty)
  }

  @Test
  func `an overtaken load changes nothing when it answers late`() async throws {
    let browsing = try GatedBrowsing(succeeding: [false, true])
    let model = ReferenceModel(library: browsing, recents: InMemorySettingsStore())
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      try await waitUntil("a request is held") { await browsing.heldCount >= 1 }
      group.addTask { await model.load() }
      try await waitUntil("two requests are held") { await browsing.heldCount >= 2 }
      await browsing.release(1)
      try await group.next()
      #expect(model.status == .ready)
      await browsing.release(0)
    }
    #expect(model.status == .ready, "the older load's failure must not replace the newer load's deck")
  }
}
