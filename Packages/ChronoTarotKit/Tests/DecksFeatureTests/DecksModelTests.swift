import DeckLibrary
import Testing
import TestSupport
@testable import DecksFeature

/// The Decks list's model (FR-DECK-1, FR-DECK-2, IAP-8): it lists what the
/// library says, asks only for an owned deck, and shows what became active.
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct DecksModelTests {
  // MARK: Internal

  @Test
  func `the list is empty until it is read, and then shows the library's decks in its order`() async {
    let model = DecksModel(library: ScriptedDeckChoosing())
    #expect(model.status == .loading)
    #expect(model.decks.isEmpty)
    #expect(model.activeDeckID == nil)
    await model.load()
    #expect(model.status == .ready)
    #expect(model.decks.map(\.id) == ["free", "bought", "locked"])
    #expect(model.decks.map(\.isOwned) == [true, true, false])
    #expect(model.activeDeckID == "free")
  }

  @Test
  func `choosing an owned deck makes it active and marks it alone`() async {
    let library = ScriptedDeckChoosing()
    let model = await Self.loaded(library)
    model.requestChoice(of: "bought")
    #expect(model.choicesAsked == 1, "the view's task is keyed on it")
    await model.completeChoice()
    #expect(await library.active == "bought")
    #expect(model.decks.filter(\.isActive).map(\.id) == ["bought"])
    #expect(model.activeDeckID == "bought")
    await model.completeChoice()
    #expect(await library.asked == ["bought"], "one tap is one choice")
  }

  @Test(arguments: ["locked", "free", "no-such-deck"])
  func `a deck not owned, already active or not listed is not asked for`(id: String) async {
    let library = ScriptedDeckChoosing()
    let model = await Self.loaded(library)
    model.requestChoice(of: id)
    await model.completeChoice()
    #expect(model.choicesAsked == 0)
    #expect(await library.asked.isEmpty)
  }

  /// The view's task is cancelled and started again by each tap, so two
  /// calls overlap: the first must finish both choices, in order.
  @Test
  func `of two fast taps the last one stays active`() async throws {
    let library = ScriptedDeckChoosing(owned: ["free", "bought", "locked"])
    let model = await Self.loaded(library)
    await library.hold()
    model.requestChoice(of: "bought")
    async let first: Void = model.completeChoice()
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    model.requestChoice(of: "locked")
    await model.completeChoice()
    #expect(await library.asked == ["bought"], "the second waits for the first")
    await library.releaseOldest()
    await first
    #expect(await library.asked == ["bought", "locked"])
    #expect(model.activeDeckID == "locked")
  }

  @Test
  func `a deck lost since the list was read is refused, and the list then says so`() async {
    let library = ScriptedDeckChoosing()
    let model = await Self.loaded(library)
    await library.setOwned(["free"])
    model.requestChoice(of: "bought")
    await model.completeChoice()
    #expect(await library.asked == ["bought"])
    #expect(model.activeDeckID == "free")
    #expect(model.decks.filter(\.isOwned).map(\.id) == ["free"])
  }

  @Test
  func `decks that cannot be read say so, and the next load tries again`() async {
    let library = ScriptedDeckChoosing(failing: true)
    let model = await Self.loaded(library)
    #expect(model.status == .failed)
    #expect(model.decks.isEmpty)
    await library.setFailing(false)
    await model.load()
    #expect(model.status == .ready)
    #expect(model.decks.count == 3)
  }

  @Test(arguments: [false, true])
  func `an older load that answers last changes nothing`(failing: Bool) async throws {
    let library = ScriptedDeckChoosing(failing: failing)
    let model = DecksModel(library: library)
    await library.hold()
    async let older: Void = model.load()
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    await library.setFailing(false)
    await library.setOwned(["free"])
    async let newer: Void = model.load()
    try await waitUntil("two requests are held") { await library.heldCount >= 2 }
    await library.releaseNewest()
    await newer
    await library.releaseOldest()
    await older
    #expect(model.status == .ready)
    #expect(model.decks.filter(\.isOwned).map(\.id) == ["free"])
  }

  @Test
  func `an older load that answers after a newer one failed does not hide the failure`() async throws {
    let library = ScriptedDeckChoosing()
    let model = DecksModel(library: library)
    await library.hold()
    async let older: Void = model.load()
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    await library.setFailing(true)
    async let newer: Void = model.load()
    try await waitUntil("two requests are held") { await library.heldCount >= 2 }
    await library.releaseNewest()
    await newer
    await library.releaseOldest()
    await older
    #expect(model.status == .failed)
  }

  /// A purchase and a restore read the list as they end, while the app reads
  /// it too because the provider told it to. Whoever finishes shows what it
  /// read: the ending would otherwise be said over a list from before it.
  @Test
  func `an older load that answers first is shown, and the newer one replaces it`() async throws {
    let library = ScriptedDeckChoosing()
    let model = DecksModel(library: library)
    await library.hold()
    async let older: Void = model.load()
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    await library.setOwned(["free"])
    async let newer: Void = model.load()
    try await waitUntil("two requests are held") { await library.heldCount >= 2 }
    await library.releaseOldest()
    await older
    #expect(model.ownedDeckIDs == ["free", "bought"])
    await library.releaseOldest()
    await newer
    #expect(model.ownedDeckIDs == ["free"])
  }

  @Test
  func `a load cancelled as the sheet closes is not a failure`() async throws {
    let library = ScriptedDeckChoosing(failing: true)
    let model = DecksModel(library: library)
    await library.hold()
    let load = Call { await model.load() }
    try await waitUntil("a request is held") { await library.heldCount >= 1 }
    load.cancel()
    await library.releaseOldest()
    try await load.value("the cancelled load ends")
    #expect(model.status == .loading)
  }

  // MARK: Private

  private static func loaded(_ library: ScriptedDeckChoosing) async -> DecksModel {
    let model = DecksModel(library: library)
    await model.load()
    return model
  }
}
