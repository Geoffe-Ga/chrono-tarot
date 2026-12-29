import DesignSystem
import Journal
import SwiftUI
import Testing
import TestSupport
@testable import JournalFeature

/// Where the Journal's list says that a delete, or the count before one,
/// failed, which of those places it scrolls to, and that asking again takes
/// the old line away (FR-JRN-9, UX-5, re: #265).
@MainActor
struct JournalFailurePlaceTests {
  // MARK: Internal

  /// A write the list can start, and where the list says that it failed.
  enum Attempt: CaseIterable {
    case swipe
    case selected
    case all
    case count

    // MARK: Internal

    @MainActor
    var place: JournalFailurePlace {
      switch self {
      case .swipe: .row(JournalFailurePlaceTests.entries[1].id)
      case .selected: .control(.deleteSelected)
      case .all: .control(.deleteAll)
      case .count: .top
      }
    }
  }

  @Test(arguments: Attempt.allCases)
  func `a failure is told beside what was used, and nowhere else`(attempt: Attempt) async throws {
    let (model, store) = try await Self.loaded()
    #expect(Self.places(in: model).isEmpty)
    #expect(model.failureToReveal == nil)
    try await Self.fail(attempt, model, store)
    #expect(Self.places(in: model) == [attempt.place])
    #expect(model.failureLine(at: attempt.place) == (attempt == .count ? .countFailed : .deleteFailed))
  }

  /// A failed count keeps its place at the top, and the list its own.
  @Test(arguments: Attempt.allCases)
  func `the list scrolls to the line, unless it is at the top`(attempt: Attempt) async throws {
    let (model, store) = try await Self.loaded()
    try await Self.fail(attempt, model, store)
    #expect(model.failureToReveal == (attempt == .count ? nil : attempt.place))
    #expect(model.writeFailures == 1)
  }

  @Test(arguments: Attempt.allCases, Attempt.allCases)
  func `asking again takes the old line away before the answer comes`(first: Attempt, second: Attempt) async throws {
    let (model, store) = try await Self.loaded()
    try await Self.fail(first, model, store)
    try await Self.ask(second, model)
    #expect(model.write != nil, "asked for, and not yet run")
    #expect(Self.places(in: model).isEmpty)
    #expect(model.writeFailureCopy == nil)
    #expect(model.failureToReveal == nil)
  }

  @Test
  func `a question answered No leaves the line, which is still true`() async throws {
    let (model, store) = try await Self.loaded()
    try await Self.fail(.selected, model, store)
    model.requestDeleteSelected()
    model.cancel()
    #expect(Self.places(in: model) == [.control(.deleteSelected)])
  }

  /// The buttons go when the wearer taps Done, which they can while the
  /// delete runs. The failure is not lost with them.
  @Test(arguments: [Attempt.selected, .all])
  func `a delete that fails after Done is told under Select`(attempt: Attempt) async throws {
    let (model, store) = try await Self.loaded()
    try await Self.ask(attempt, model)
    model.endSelecting()
    await store.failNextWrite()
    await model.completeWrite()
    #expect(Self.places(in: model) == [.control(.select)])
    #expect(model.failureToReveal == .control(.select))
  }

  @Test
  func `two swipes that fail together each have a line, and the list scrolls to the later`() async throws {
    let (model, store) = try await Self.loaded()
    await store.failNextWrite(2)
    model.delete(Self.entries[2])
    model.delete(Self.entries[0])
    await model.completeWrite()
    #expect(Self.places(in: model) == [.row(Self.entries[0].id), .row(Self.entries[2].id)])
    #expect(model.failureToReveal == .row(Self.entries[0].id))
  }

  @Test
  func `a delete that fails on an entry's page leaves the list under it where it was`() async throws {
    let (model, store) = try await Self.loaded()
    model.open(Self.entries[1])
    try await Self.fail(.swipe, model, store)
    #expect(model.failureToReveal == nil)
    #expect(model.deleteFailed(for: Self.entries[1].id))
    model.path = []
    #expect(Self.places(in: model) == [.row(Self.entries[1].id)], "and its row says so on the way back")
  }

  /// A widget opens an entry the list has not loaded, which has no row.
  @Test
  func `a delete of an entry the list does not hold is told at the top`() async throws {
    let (model, store) = try await Self.loaded()
    let unlisted = JournalModels.newer(1)
    model.open(unlisted)
    model.requestDelete(unlisted.id)
    try model.confirm(#require(model.confirmation))
    model.path = []
    await store.failNextWrite()
    await model.completeWrite()
    #expect(model.failureLine(at: .top) == .deleteFailed)
    #expect(model.failureToReveal == nil)
  }

  @Test(arguments: Attempt.allCases)
  func `each failure is read to VoiceOver once, in the words of its line`(attempt: Attempt) async throws {
    let record = NoteEditorRecord()
    let (model, store) = try await Self.loaded { record.record($0) }
    try await Self.fail(attempt, model, store)
    #expect(record.posted == [attempt == .count ? .countFailed : .deleteFailed])
    #expect(record.posted.map(\.copy) == [model.failureLine(at: attempt.place)])
  }

  /// The parts are drawn, not the page (`JournalViewTests`).
  @Test
  func `the day of a failed swipe, and the buttons after a failed Delete All, are taller by the line`() async throws {
    let (model, store) = try await Self.loaded()
    let view = JournalView(model: model)
    let day = try #require(model.days.first)
    let dayBefore = try Self.height(view.section(for: day))
    try await Self.fail(.swipe, model, store)
    let line = try Self.height(JournalFailureLine(.deleteFailed, at: Attempt.swipe.place))
    #expect(try abs(Self.height(view.section(for: day)) - dayBefore - line) <= 2)
    model.beginSelecting()
    let buttonsBefore = try Self.height(JournalSelectionFooter(model: model))
    try await Self.fail(.all, model, store)
    // The line takes the place of the gap between Delete All and Done.
    let grown = line - Spacing.small
    #expect(try abs(Self.height(JournalSelectionFooter(model: model)) - buttonsBefore - grown) <= 2)
  }

  /// The line comes right under the button that failed.
  @Test
  func `the buttons under the list are Select, or the two deletes and Done, and one that failed is named`(
  ) async throws {
    let (model, store) = try await Self.loaded()
    #expect(model.controls == [.select])
    model.beginSelecting()
    #expect(model.controls == [.deleteSelected, .deleteAll, .selectDone])
    #expect(model.failedControl == nil)
    try await Self.fail(.selected, model, store)
    #expect(model.failedControl == .deleteSelected)
    try await Self.fail(.all, model, store)
    #expect(model.failedControl == .deleteAll)
    try await Self.fail(.count, model, store)
    #expect(model.failedControl == nil, "told at the top")
  }

  /// `ImageRenderer` neither scrolls a list nor splits its sections, so both
  /// are read from the source, whole lines only.
  @Test
  func `the list scrolls to the line, a row between the button that failed and those below it`() throws {
    let folder = "Packages/ChronoTarotKit/Sources/JournalFeature"
    let list = try Repository.sourceLines("\(folder)/JournalView.swift")
    #expect(list.contains(".reveals(model.failureToReveal, after: model.writeFailures, isRow: true)"))
    #expect(list.contains("if let failure = model.failureLine(at: .top) {"))
    #expect(try Repository.sourceLines("\(folder)/JournalFailureLine.swift").contains(".revealed(as: place)"))
    let lines = try Repository.sourceLines("\(folder)/JournalSelectionFooter.swift")
    let row = try #require(lines.firstIndex(of: "JournalFailureLine(failure, at: .control(failed))"))
    #expect(lines[row - 1] == "Section {")
    #expect(Array(lines[(row + 1) ... (row + 2)]) == ["} footer: {", "stack(controls.dropFirst(split))"])
    let above = try #require(lines.firstIndex(of: "stack(controls.prefix(split))"))
    #expect(above < row)
  }

  // MARK: Private

  /// Three entries, oldest first.
  private static let entries = JournalModels.entries(3)

  /// About the width of the Journal on a 40 mm watch.
  private static let width = 160.0

  /// Every place the list can say it.
  private static var places: [JournalFailurePlace] {
    [.top, .control(.deleteSelected), .control(.deleteAll), .control(.selectDone), .control(.select)] + entries
      .map { .row($0.id) }
  }

  /// Where `model`'s list says that something failed.
  private static func places(in model: JournalModel) -> Set<JournalFailurePlace> {
    Set(places.filter { model.failureLine(at: $0) != nil })
  }

  /// A model over a gated store holding ``entries``, loaded.
  private static func loaded(
    announce: @escaping @MainActor (JournalAnnouncement) -> Void = { _ in
      // Nobody is listening.
    },
  ) async throws -> (JournalModel, GatedReadJournalStore) {
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModel(
      store: store,
      decks: JournalModels.library(),
      calendar: JournalModels.london(),
      announce: announce,
    )
    await model.load()
    return (model, store)
  }

  /// Asks `model` for `attempt`, saying yes to its question, and leaves the
  /// write to be run. Delete All's count, which comes before its question, is
  /// run.
  private static func ask(_ attempt: Attempt, _ model: JournalModel) async throws {
    switch attempt {
    case .swipe:
      model.delete(entries[1])

    case .selected:
      model.beginSelecting()
      model.toggle(entries[0].id)
      model.requestDeleteSelected()
      try model.confirm(#require(model.confirmation))

    case .all:
      model.beginSelecting()
      model.requestDeleteAll()
      await model.completeWrite()
      try model.confirm(#require(model.confirmation))

    case .count:
      model.beginSelecting()
      model.requestDeleteAll()
    }
  }

  /// Asks `model` for `attempt`, and has `store` fail it.
  private static func fail(_ attempt: Attempt, _ model: JournalModel, _ store: GatedReadJournalStore) async throws {
    try await ask(attempt, model)
    await store.failNextWrite()
    await model.completeWrite()
  }

  /// How tall `content`, one part under another, draws.
  private static func height(_ content: some View) throws -> Double {
    let stack = VStack(spacing: 0) { content }.buttonStyle(.plain)
    return try #require(Rendered.size(of: stack, width: width)).height
  }
}
