import DeckLibrary
import Settings
import Testing
import TestSupport
@testable import AppShell

/// Which lost deck the wearer is told of, and that they are told once for
/// each loss (IAP-4, docs/adr/0039).
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct LostDeckNoticeTests {
  // MARK: Internal

  @Test
  func `the deck the wearer chose and no longer owns is told, with the deck now in use`() async {
    let notice = Self.notice(ScriptedCatalog(chosen: Self.premium))
    #expect(notice.waiting == nil)
    await notice.check()
    #expect(notice.waiting == LostDeck(id: Self.premium, name: "The premium deck", inUse: "The free deck"))
  }

  @Test
  func `nothing is told of a deck still owned, one not in use, or one gone from the app`() async {
    for catalog in [
      ScriptedCatalog(owned: [Self.premium], chosen: Self.premium),
      ScriptedCatalog(owned: [Self.other], chosen: Self.other),
      ScriptedCatalog(chosen: nil),
      ScriptedCatalog(chosen: "free"),
      ScriptedCatalog(chosen: "gone"),
    ] {
      let notice = Self.notice(catalog)
      await notice.check()
      #expect(notice.waiting == nil)
    }
  }

  @Test
  func `once the wearer has closed it, the same loss is not told again, now or after a relaunch`() async throws {
    let settings = InMemorySettingsStore()
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = Self.notice(catalog, settings)
    await notice.check()
    try notice.acknowledge(#require(notice.waiting))
    #expect(notice.waiting == nil)
    await notice.check()
    #expect(notice.waiting == nil, "even before the list is saved")
    await notice.save()
    #expect(await settings.list(.toldLostDecks) == [Self.premium])

    let relaunched = Self.notice(catalog, settings)
    await relaunched.check()
    #expect(relaunched.waiting == nil)
  }

  @Test
  func `a notice never closed is told again after a relaunch`() async {
    let settings = InMemorySettingsStore()
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = Self.notice(catalog, settings)
    await notice.check()
    await notice.save()
    #expect(await settings.list(.toldLostDecks).isEmpty)
    let relaunched = Self.notice(catalog, settings)
    await relaunched.check()
    #expect(relaunched.waiting?.id == Self.premium)
  }

  @Test
  func `a deck owned again and then lost again is told again`() async {
    let settings = InMemorySettingsStore(lists: [.toldLostDecks: [Self.other, Self.premium]])
    let catalog = ScriptedCatalog(owned: [Self.premium], chosen: Self.premium)
    let notice = Self.notice(catalog, settings)
    await notice.check()
    #expect(notice.changes == 1, "the root view's task that saves is keyed on it")
    await notice.save()
    #expect(await settings.list(.toldLostDecks) == [Self.other], "only the deck owned again is forgotten")
    await catalog.set(owned: [], chosen: Self.premium)
    await notice.check()
    #expect(notice.waiting?.id == Self.premium)
  }

  @Test
  func `a notice still waiting is dropped once the deck is back, or another is chosen`() async {
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = Self.notice(catalog)
    await notice.check()
    #expect(notice.waiting != nil)
    await catalog.set(owned: [Self.premium], chosen: Self.premium)
    await notice.check()
    #expect(notice.waiting == nil)

    await catalog.set(owned: [], chosen: Self.premium)
    await notice.check()
    #expect(notice.waiting != nil)
    await catalog.set(owned: [Self.other], chosen: Self.other)
    await notice.check()
    #expect(notice.waiting == nil)
  }

  @Test
  func `while what is owned is unknown, nothing is told and nothing told is forgotten`() async {
    let settings = InMemorySettingsStore(lists: [.toldLostDecks: [Self.other]])
    let catalog = ScriptedCatalog(chosen: Self.premium)
    await catalog.fail(.ownershipUnknown(Self.premium))
    let notice = Self.notice(catalog, settings)
    await notice.check()
    #expect(notice.waiting == nil)
    await catalog.fail(nil)
    await notice.check()
    #expect(notice.waiting != nil)
    await catalog.fail(.ownershipUnknown(Self.premium))
    await notice.check()
    #expect(notice.waiting != nil, "a read that fails changes nothing")
    #expect(await settings.list(.toldLostDecks) == [Self.other])
  }

  /// The root view cancels a check each time the decks change, and starts
  /// another. The first may still be answered, last, with what was so then.
  @Test
  func `a check whose task was cancelled changes nothing, even if it answers last`() async throws {
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = Self.notice(catalog)
    await catalog.hold()
    let overtaken = Call { await notice.check() }
    try await waitUntil("the decks are being read") { await catalog.isHeld }
    overtaken.cancel()
    await catalog.set(owned: [Self.premium], chosen: Self.premium)
    await catalog.release()
    try await overtaken.value("the check ends")
    #expect(notice.waiting == nil)
  }

  /// An alert that is closing can still take a tap.
  @Test
  func `closing a notice twice, or one no longer waiting, tells nothing more`() async throws {
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = Self.notice(catalog)
    await notice.check()
    let lost = try #require(notice.waiting)
    await catalog.set(owned: [Self.premium], chosen: Self.premium)
    await notice.check()
    let changes = notice.changes
    notice.acknowledge(lost)
    #expect(notice.changes == changes)
    await catalog.set(owned: [], chosen: Self.premium)
    await notice.check()
    #expect(notice.waiting == lost)
    notice.acknowledge(lost)
    notice.acknowledge(lost)
    #expect(notice.changes == changes + 1)
  }

  @Test
  func `a change made while the list is being saved is saved after it, by the same call`() async throws {
    let store = HeldListStore(stored: [Self.other])
    let catalog = ScriptedCatalog(chosen: Self.premium)
    let notice = LostDeckNotice(library: catalog, store: store)
    await notice.check()
    try notice.acknowledge(#require(notice.waiting))
    let saving = Call { await notice.save() }
    try await waitUntil("the list is being saved") { await store.isHeld }
    await catalog.set(owned: [Self.premium, Self.other], chosen: Self.premium)
    await notice.check()
    let second = Call { await notice.save() }
    try await second.value("a second save leaves it to the first")
    #expect(await store.written.isEmpty)
    await store.open()
    try await saving.value("the save ends")
    #expect(await store.written == [[Self.other, Self.premium], []])
    #expect(await store.readCount == 1, "the list is read once and kept")
  }

  @Test
  func `with nothing changed, nothing is saved`() async {
    let store = HeldListStore(stored: [Self.other])
    await store.open()
    let notice = LostDeckNotice(library: ScriptedCatalog(), store: store)
    await notice.save()
    await notice.check()
    await notice.save()
    #expect(await store.written.isEmpty)
    #expect(notice.changes == 0)
  }

  // MARK: Private

  private static let premium = ScriptedCatalog.premium
  private static let other = ScriptedCatalog.other

  private static func notice(
    _ catalog: ScriptedCatalog,
    _ settings: InMemorySettingsStore = InMemorySettingsStore(),
  ) -> LostDeckNotice {
    LostDeckNotice(library: catalog, store: settings)
  }
}
