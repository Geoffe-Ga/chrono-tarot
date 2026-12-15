import Journal
import SwiftUI
import Testing
import TestSupport
@testable import JournalFeature

/// The Journal's views draw every state of the model, and each day's header
/// is a heading that wraps at the largest text sizes (FR-JRN-1, A11Y-1,
/// A11Y-2). The view's tasks are not run here: `ImageRenderer` does not fire
/// `task` or `onAppear` dependably, so what they call is tested on the model.
@MainActor
struct JournalViewTests {
  // MARK: Internal

  @Test
  func `the journal view lays out every state of its model`() async throws {
    let empty = try JournalModels.model(InMemoryJournalStore())
    _ = JournalView(model: empty).body
    let failed = try JournalModels.model(FailingJournalStore())
    await failed.load()
    _ = JournalView(model: failed).body
    let store = await JournalModels.gated(holding: JournalModels.entries(60))
    let pageFailed = try JournalModels.model(store)
    await pageFailed.load()
    await store.failNextRead()
    await pageFailed.loadMore()
    #expect(pageFailed.pageFailed)
    _ = JournalView(model: pageFailed).body
    let listed = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(3)))
    await listed.load()
    let view = JournalView(model: listed)
    _ = view.body
    let day = try #require(listed.days.first)
    _ = view.section(for: day)
    let entry = try #require(listed.entries.first)
    _ = view.row(for: entry)
    let thumbnail = try #require(listed.thumbnail(for: entry))
    _ = JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: thumbnail, time: "12:30 AM").body
    #expect(day.entries.count == 3)
  }

  /// A11Y-2: a header too long for one line wraps onto another rather than
  /// truncating. Real at `.accessibility5` on the watch legs only
  /// (`Rendered`).
  @Test
  func `a day's header wraps rather than truncates`() throws {
    let short = try #require(Rendered.size(
      of: JournalDayHeader(title: "Dec 13, 2026").dynamicTypeSize(.accessibility5),
      width: Self.width,
    ))
    let long = try #require(Rendered.size(
      of: JournalDayHeader(title: "Wednesday, 13 December 2026, in a long locale").dynamicTypeSize(.accessibility5),
      width: Self.width,
    ))
    #expect(long.height > short.height)
  }

  /// A11Y-1: VoiceOver reads each day's header as a heading. Traits cannot
  /// be read back from a SwiftUI view in a unit test, so the header's source
  /// is checked for the modifier.
  @Test
  func `a day's header is a heading`() throws {
    let source = try String(
      contentsOf: Repository.root
        .appending(path: "Packages/ChronoTarotKit/Sources/JournalFeature/JournalDayHeader.swift"),
      encoding: .utf8,
    )
    #expect(source.contains(".accessibilityAddTraits(.isHeader)"))
  }

  // MARK: Private

  /// About the width of the Journal on a 40 mm watch.
  private static let width = 160.0
}
