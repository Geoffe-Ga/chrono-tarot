import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

@MainActor
struct JournalModelTests {
  // MARK: Internal

  @Test
  func `the list is empty before it loads`() {
    let model = JournalModel(store: InMemoryJournalStore())
    #expect(model.entries.isEmpty)
    #expect(!model.loadFailed)
  }

  @Test
  func `loading lists the saved draws newest first`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    try await store.append(Self.fool)
    try await store.append(Self.magician)
    let model = JournalModel(store: store)
    await model.load()
    #expect(model.entries == [Self.magician, Self.fool])
    #expect(!model.loadFailed)
  }

  @Test
  func `loading again shows a draw saved after the first load`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    let model = JournalModel(store: store)
    await model.load()
    #expect(model.entries.isEmpty)
    try await store.append(Self.fool)
    await model.load()
    #expect(model.entries == [Self.fool])
  }

  @Test
  func `a journal that cannot be read is reported`() async {
    let model = JournalModel(store: FailingJournalStore())
    await model.load()
    #expect(model.loadFailed)
    #expect(model.entries.isEmpty)
  }

  @Test
  func `a journal that could not be read and then can be clears the failure`() async throws {
    let store = RecoveringJournalStore(failures: 1)
    let model = JournalModel(store: store)
    await model.load()
    #expect(model.loadFailed)
    try await store.append(Self.fool)
    await model.load()
    #expect(!model.loadFailed, "a successful load should clear the earlier failure")
    #expect(model.entries == [Self.fool])
  }

  @Test
  func `a load that a newer load overtook does not overwrite the newer list`() async {
    let store = GatedReadJournalStore()
    let model = JournalModel(store: store)
    await store.holdNextRead(answering: [])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld {
        await Task.yield()
      }
      await store.append(Self.fool)
      await model.load()
      #expect(model.entries == [Self.fool])
      await store.release()
    }
    #expect(model.entries == [Self.fool], "an older load that answers late must not overwrite a newer one")
    #expect(!model.loadFailed)
  }

  @Test
  func `a load whose task was cancelled changes nothing`() async {
    let store = GatedReadJournalStore()
    await store.append(Self.fool)
    let model = JournalModel(store: store)
    await model.load()
    await store.holdNextRead(answering: [])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !store.isHeld {
        await Task.yield()
      }
      // As SwiftUI cancels the Journal's load task when its key changes.
      group.cancelAll()
      await store.release()
    }
    #expect(model.entries == [Self.fool], "a cancelled load must not replace the list")
  }

  @Test
  func `the journal view lays out every state of its model`() async throws {
    let empty = JournalModel(store: InMemoryJournalStore())
    _ = JournalView(model: empty).body
    let failed = JournalModel(store: FailingJournalStore())
    await failed.load()
    _ = JournalView(model: failed).body
    let store: any JournalStore = InMemoryJournalStore()
    try await store.append(Self.fool)
    let listed = JournalModel(store: store)
    await listed.load()
    _ = JournalView(model: listed).body
    _ = JournalRow(entry: Self.fool).body
    #expect(listed.entries.count == 1)
  }

  // MARK: Private

  private static let fool = JournalEntry(
    id: SequentialIDs.id(1),
    position: CardPosition.allCases[0],
    orientation: .upright,
    cardTitle: "The Fool",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
  )
  private static let magician = JournalEntry(
    id: SequentialIDs.id(2),
    position: CardPosition.allCases[1],
    orientation: .upright,
    cardTitle: "The Magician",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
  )
}
