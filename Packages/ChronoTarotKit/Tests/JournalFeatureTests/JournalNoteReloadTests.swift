import Foundation
import Journal
import Testing
@testable import JournalFeature

/// A note saved in the Journal's editor while a read of the journal is under
/// way stays saved on screen (re: #233): the read may answer with the note
/// as it was before the save. What else the read brings, such as a draw
/// saved meanwhile, still shows, and no page is skipped or repeated.
@MainActor
struct JournalNoteReloadTests {
  // MARK: Internal

  /// A read of the newest entries: the reload on screen, or the refresh off
  /// screen.
  enum Reload: CaseIterable {
    case onScreen
    case offScreen

    // MARK: Internal

    @MainActor
    func run(_ model: JournalModel) async {
      switch self {
      case .onScreen: await model.load()
      case .offScreen: await model.loadNewest()
      }
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: Reload.allCases)
  func `a reload that read before a note was saved keeps the note, and brings in a new draw`(
    reload: Reload,
  ) async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let noted = model.entries[3]
    model.open(noted)
    let drawn = JournalModels.newer(1)
    await store.append(drawn)
    await store.holdNextRead(answering: saved + [drawn])
    await Self.save(on: noted, in: model, of: store) { await reload.run(model) }
    #expect(model.entries.first == drawn, "the draw the reload read shows")
    #expect(model.entries.first { $0.id == noted.id }?.note == Self.note)
    #expect(model.days.flatMap(\.entries) == model.entries)
    #expect(model.detail(for: noted.id, locale: Self.posix)?.note == Self.note)
    await Self.expectEveryPage(of: model, matches: store)
  }

  /// A detail can be open on an entry a reload's window stopped short of,
  /// which the next page then brings back into the list.
  @Test(.timeLimit(.minutes(1)))
  func `a next page read before a note was saved lists the saved note`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    let noted = try await Self.openPastWindow(of: model, over: store)
    #expect(!model.entries.contains(noted), "the window stops short of the entry")
    let answer = await store.entries()
    await store.holdNextRead(answering: answer)
    await Self.save(on: noted, in: model, of: store) { await model.loadMore() }
    #expect(model.entries.first { $0.id == noted.id }?.note == Self.note)
    #expect(model.detail(for: noted.id, locale: Self.posix)?.note == Self.note)
    await Self.expectEveryPage(of: model, matches: store)
  }

  /// The reload reads again, by itself, the entry of an open detail its page
  /// does not hold. Off screen that entry is still listed, so both show it.
  @Test(.timeLimit(.minutes(1)), arguments: Reload.allCases)
  func `a detail past the page, read again before a note was saved, keeps the note`(
    reload: Reload,
  ) async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    let noted: JournalEntry
    switch reload {
    case .onScreen:
      noted = try await Self.openPastWindow(of: model, over: store)
    case .offScreen:
      try await JournalModels.loadPages(2, of: model)
      noted = model.entries[80]
      model.open(noted)
    }
    let answer = await store.entries()
    await store.holdNextHolding(answering: answer)
    await Self.save(on: noted, in: model, of: store) { await reload.run(model) }
    #expect(model.path == [.entry(noted.id)])
    #expect(model.detail(for: noted.id, locale: Self.posix)?.note == Self.note)
    #expect(model.opened[noted.id]?.note == Self.note)
    await Self.expectEveryPage(of: model, matches: store)
  }

  /// The page has answered, but the reload shows it only once its decks are
  /// found, and the note can be saved between the two.
  @Test(.timeLimit(.minutes(1)))
  func `a note saved while a reload finds its decks stays saved`() async throws {
    let saved = JournalModels.entries(3)
    let store = try await JournalModels.store(holding: saved)
    let decks = try GatedDeckLookup(library: JournalModels.library())
    let model = try JournalModel(store: store, decks: decks, calendar: JournalModels.london())
    await model.load(findingArt: false)
    model.open(saved[1])
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await model.load() }
      while await !decks.isHeld, !Task.isCancelled {
        await Task.yield()
      }
      await Self.save(on: saved[1], in: model)
      await decks.release()
    }
    #expect(model.entries.map(\.note) == [nil, Self.note, nil])
  }

  /// A saved note is kept only against reads that began before it: one that
  /// begins after shows the journal as it is, whatever changed it since.
  @Test
  func `a reload after a note was saved shows a note changed elsewhere since`() async throws {
    let saved = JournalModels.entries(3)
    let store = try await JournalModels.store(holding: saved)
    let model = try JournalModels.model(store)
    await model.load()
    model.open(saved[1])
    await Self.save(on: saved[1], in: model)
    _ = try await store.setNote("Written in Draw.", forEntry: saved[1].id)
    await model.load()
    #expect(model.entries.map(\.note) == [nil, "Written in Draw.", nil])
  }

  // MARK: Private

  /// The note the wearer saves.
  private static let note = "Seen at last."

  private static let posix = Locale(identifier: "en_US_POSIX")

  /// Saves the note on `entry` in the Journal's editor, as the wearer does.
  private static func save(on entry: JournalEntry, in model: JournalModel) async {
    model.editNote(entry.id)
    model.noteEditor?.draft = note
    model.noteEditor?.requestSave()
    await model.noteEditor?.completeRequest()
    #expect(model.noteSaves == 1)
  }

  /// Runs `read`, saves the note on `entry` while `store` holds that read,
  /// then lets it answer.
  private static func save(
    on entry: JournalEntry,
    in model: JournalModel,
    of store: GatedReadJournalStore,
    during read: @escaping @MainActor @Sendable () async -> Void,
  ) async {
    await withTaskGroup(of: Void.self) { group in
      group.addTask { await read() }
      while await !store.isReading, !Task.isCancelled {
        await Task.yield()
      }
      await save(on: entry, in: model)
      await store.release()
      await store.releaseHolding()
    }
  }

  /// Loads two pages of `model`, opens the oldest entry loaded, and reloads
  /// after a new draw, so the window stops short of the open entry.
  private static func openPastWindow(
    of model: JournalModel,
    over store: GatedReadJournalStore,
  ) async throws -> JournalEntry {
    try await JournalModels.loadPages(2, of: model)
    let oldest = try #require(model.entries.last)
    model.open(oldest)
    await store.append(JournalModels.newer(1))
    await model.load()
    return oldest
  }

  /// Scrolls `model` to its end, and expects every entry of `store` once, in
  /// order, as saved.
  private static func expectEveryPage(of model: JournalModel, matches store: GatedReadJournalStore) async {
    while model.hasMore, !Task.isCancelled {
      await model.loadMore()
    }
    #expect(await model.entries == JournalModels.newestFirst(store.entries()))
  }
}
