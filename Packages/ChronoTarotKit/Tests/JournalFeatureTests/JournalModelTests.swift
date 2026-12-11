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
    position: CardPosition.allCases[0],
    orientation: .upright,
    cardTitle: "The Fool",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
  )
  private static let magician = JournalEntry(
    position: CardPosition.allCases[1],
    orientation: .upright,
    cardTitle: "The Magician",
    drawnAt: Date(timeIntervalSince1970: 1_800_000_060),
  )
}
