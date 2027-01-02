import Foundation
import Journal
import Testing
import TestSupport
@testable import JournalFeature

/// An open entry detail and note editor stay in step with the store through
/// the refresh of the newest page the Journal makes off screen, even for an
/// entry past that page (re: #182).
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct JournalOffScreenDetailTests {
  // MARK: Internal

  /// An open detail stays in step with the store even past the page read:
  /// only its own entry is read, and its row agrees with it.
  @Test
  func `a note changed off screen shows in an open detail past the newest page`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let opened = model.entries[80]
    model.open(opened)
    let changed = try await store.setNote("Written in Draw.", forEntry: opened.id)

    await model.loadNewest()

    #expect(model.path == [.entry(opened.id)])
    #expect(model.detail(for: opened.id, locale: Self.posix)?.note == "Written in Draw.")
    #expect(model.entries[80] == changed)
    #expect(model.days.flatMap(\.entries) == model.entries)
    #expect(model.entries.count == 100)
    #expect(await store.holdingReads == 1)
  }

  @Test
  func `an entry gone off screen takes its open detail and its row with it`() async throws {
    let saved = JournalModels.entries(120)
    let store = await JournalModels.gated(holding: saved)
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let opened = model.entries[80]
    model.open(opened)
    model.editNote(opened.id)
    await store.remove(opened.id)

    await model.loadNewest()

    #expect(model.path.isEmpty)
    #expect(model.noteEditor == nil, "its editor goes with it, writing nothing")
    await model.loadMore()
    #expect(model.entries == JournalModels.newestFirst(saved.filter { $0.id != opened.id }), "no entry is skipped")
  }

  /// The note editor open over a detail past the page read keeps its draft.
  @Test
  func `a refresh leaves an open note editor and its draft alone`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let opened = model.entries[80]
    model.open(opened)
    model.editNote(opened.id)
    model.noteEditor?.draft = "Half written"
    await model.loadNewest()
    #expect(model.noteEditor?.entryID == opened.id)
    #expect(model.noteEditor?.draft == "Half written")
  }

  /// A detail opened while the refresh checks another was not part of the
  /// check, so an answer without it says nothing about it.
  @Test
  func `a detail opened during the check of another stays`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(120))
    let model = try JournalModels.model(store)
    try await JournalModels.loadPages(2, of: model)
    let first = model.entries[80]
    let second = model.entries[90]
    model.open(first)
    await store.holdNextHolding(answering: [first])
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { await model.loadNewest() }
      try await waitUntil("the journal holds the check") { await store.isHoldingHeld }
      model.open(second)
      await store.releaseHolding()
    }
    #expect(model.path == [.entry(first.id), .entry(second.id)])
  }

  // MARK: Private

  /// A locale whose formats do not change between releases.
  private static let posix = Locale(identifier: "en_US_POSIX")
}
