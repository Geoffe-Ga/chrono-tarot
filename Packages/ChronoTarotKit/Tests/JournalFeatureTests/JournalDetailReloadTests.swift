import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// An open entry detail survives the Journal's reloads, which follow every
/// save and change of page, while its entry is in the journal, and is
/// popped once the store no longer holds it (AC 10). Opening detail reads
/// no page of the journal.
@MainActor
struct JournalDetailReloadTests {
  // MARK: Internal

  /// A reload, which follows every save and change of page, keeps an open
  /// detail while its entry is still in the journal, and pops it if not.
  @Test
  func `a reload keeps an open detail whose entry remains and pops one whose entry is gone`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)

    await model.load()
    #expect(model.path == [.entry(Self.tower.id)])
    let kept = try #require(model.detail(for: Self.tower.id, locale: Self.posix))
    #expect(kept.art != .finding, "a reload keeps the art found")

    await store.remove(Self.tower.id)
    await model.load()
    #expect(model.path.isEmpty, "the entry is gone from the journal, so its detail is popped")
  }

  /// AC 10: a reload reads as many entries as are loaded, so after a save
  /// the oldest loaded entry falls outside its window. It is not gone, so
  /// its open detail stays, and still reads as it did.
  @Test
  func `a reload keeps an open detail whose entry is past the reload's window`() async throws {
    let entries = JournalModels.entries(60)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    await model.loadMore()
    let oldest = try #require(model.entries.last)
    #expect(model.entries.count == 60)
    model.open(oldest)

    await store.append(JournalEntry.fixture(
      id: SequentialIDs.id(500),
      drawnAt: Date(timeIntervalSince1970: 1_900_000_000),
    ))
    await model.load()

    #expect(!model.entries.contains(oldest), "the reload's window stops short of the oldest entry")
    #expect(model.path == [.entry(oldest.id)], "its entry is still in the journal, so its detail stays")
    #expect(try #require(model.detail(for: oldest.id, locale: Self.posix)).entry == oldest)
  }

  /// Closing a detail forgets the entry it opened, so an entry later gone
  /// from the journal has no detail to show.
  @Test
  func `a closed detail forgets its entry`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    model.path = []
    await store.remove(Self.tower.id)
    await model.load()
    #expect(model.detail(for: Self.tower.id, locale: Self.posix) == nil)
  }

  /// A reload whose check of the store a newer reload overtook pops
  /// nothing: its answer predates an entry the newer reload showed and the
  /// wearer opened.
  @Test
  func `a reload overtaken while it checks the store leaves the path alone`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await store.remove(Self.tower.id)
    // The first reload's check answers from before the newer entry.
    await store.holdNextEntries(answering: [Self.fool])
    let newer = JournalEntry.fixture(id: SequentialIDs.id(50), drawnAt: Date(timeIntervalSince1970: 1_900_000_000))
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isEntriesHeld {
        await Task.yield()
      }
      await store.append(newer)
      await model.load()
      #expect(model.path.isEmpty, "the newer reload pops the gone entry's detail")
      model.open(newer)
      await store.releaseEntries()
    }
    #expect(model.path == [.entry(newer.id)], "the overtaken reload must not pop the newer entry's detail")
  }

  /// A store that cannot say whether an entry is gone pops nothing.
  @Test
  func `a reload that cannot confirm an entry is gone keeps its detail`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await store.remove(Self.tower.id)
    await store.failNextEntries()
    await model.load()
    #expect(model.path == [.entry(Self.tower.id)])
  }

  @Test
  func `a reload that fails keeps an open detail`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(Self.tower)
    await store.failNextRead()
    await model.load()
    #expect(model.loadFailed)
    #expect(model.path == [.entry(Self.tower.id)])
  }

  /// Opening detail reads no page of the journal: only the art is looked up.
  @Test
  func `opening detail does not reload the journal`() async throws {
    let store = GatedReadJournalStore()
    await store.append(Self.tower)
    let model = try JournalModels.model(store)
    await model.load()
    let reads = await store.pageReads
    model.open(Self.tower)
    await model.findArt(forDetail: Self.tower.id)
    #expect(await store.pageReads == reads)
  }

  // MARK: Private

  /// A locale whose formats do not change between releases.
  private static let posix = Locale(identifier: "en_US_POSIX")

  private static let fool = JournalEntry.fixture(
    id: SequentialIDs.id(1),
    position: CardPosition.allCases[0],
    cardTitle: "The Fool",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
  )
  private static let tower = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[16],
    orientation: .reversed,
    cardTitle: "The Tower",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
  )

  /// A loaded model over a journal holding `entries`.
  private static func model(holding entries: [JournalEntry]) async throws -> JournalModel {
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    return model
  }
}
