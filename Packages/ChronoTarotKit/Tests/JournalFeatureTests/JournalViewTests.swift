import DesignSystem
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

  /// An empty journal, and one that cannot be read, each draw their own
  /// line, and only that line. The parts are drawn, not the page: a `List`
  /// and a `NavigationStack` are beyond `ImageRenderer`.
  @Test
  func `an empty journal draws its empty line, and a failed one its failure`() async throws {
    let blank = try JournalModels.model(InMemoryJournalStore())
    let empty = JournalView(model: blank)
    #expect(Self.size(empty.statusLine) == Self.size(JournalCopy.empty.text.font(Typography.body)))
    #expect(Self.size(empty.statusLine) != nil)
    let model = try JournalModels.model(FailingJournalStore())
    await model.load()
    let failed = JournalView(model: model)
    #expect(Self.size(failed.statusLine) == Self.size(JournalCopy.loadFailed.text.font(Typography.caption)))
    #expect(Self.size(failed.statusLine) != nil)
    for view in [empty, failed] {
      _ = view.body
      #expect(Self.size(view.pageFailureLine) == nil)
    }
    #expect(blank.failureLine(at: .top) == nil)
    #expect(model.failureLine(at: .top) == nil)
  }

  /// A page that fails draws its line at the end of the list, and the
  /// status line at the top stays away, since the entries loaded still show.
  @Test
  func `a failed page draws its line, and the entries stay`() async throws {
    let store = await JournalModels.gated(holding: JournalModels.entries(60))
    let model = try JournalModels.model(store)
    await model.load()
    let view = JournalView(model: model)
    #expect(Self.size(view.pageFailureLine) == nil)
    await store.failNextRead()
    await model.loadMore()
    _ = view.body
    #expect(Self.size(view.pageFailureLine) == Self.size(JournalCopy.pageFailed.text.font(Typography.caption)))
    #expect(Self.size(view.pageFailureLine) != nil)
    #expect(Self.size(view.statusLine) == nil)
    #expect(model.entries.count == 50)
  }

  /// A listed day draws a row for each entry under its header, and a row is
  /// as tall as its thumbnail at least, so the art is never clipped.
  @Test
  func `a listed day draws its header and a row for each entry`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(3)))
    await model.load()
    let view = JournalView(model: model)
    _ = view.body
    #expect(Self.size(view.statusLine) == nil, "neither empty nor failed")
    let day = try #require(model.days.first)
    #expect(day.entries.count == 3)
    let header = try #require(Self.size(JournalDayHeader(title: model.title(of: day, locale: .current))))
    var rows = 0.0
    for entry in day.entries {
      let thumbnail = try #require(model.thumbnail(for: entry))
      let row = JournalRow(
        entry: entry,
        spokenTitle: entry.cardTitle,
        thumbnail: thumbnail,
        time: model.time(of: entry, locale: .current),
      )
      let height = try #require(Self.size(row)).height
      #expect(height >= Spacing.rowThumbnail / thumbnail.aspectRatio)
      rows += height
    }
    let section = VStack(spacing: 0) { view.section(for: day) }.buttonStyle(.plain)
    let drawn = try #require(Self.size(section))
    #expect(Double(drawn.width) <= Self.width)
    #expect(abs(drawn.height - header.height - rows) <= 2, "within a point of rounding at each end")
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

  /// The size `view` draws at the page's width, or `nil` if it draws
  /// nothing.
  private static func size(_ view: some View) -> CGSize? {
    Rendered.size(of: view, width: width)
  }
}
