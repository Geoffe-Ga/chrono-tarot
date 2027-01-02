import Foundation
import Journal
import SwiftUI
import Testing
import TestSupport
@testable import JournalFeature

/// The views behind notes and deletes: the note editor in every state, its
/// counter and lines, the Journal while choosing, and the row's checkmark,
/// each reflowing at the largest text sizes (A11Y-2). The views' tasks are
/// not run here: `ImageRenderer` does not fire `task` dependably, so what
/// they call is tested on the models.
@MainActor
struct JournalEditViewTests {
  // MARK: Internal

  @Test
  func `the editor lays out with and without a note, cut, and after a failure`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let plain = NoteEditorScreen(model: Self.editor(store, note: nil))
    _ = plain.body
    #expect(plain.failureLine == nil)
    let withNote = NoteEditorScreen(model: Self.editor(store, note: "Asked about the move."))
    _ = withNote.body
    let cut = Self.editor(store, note: nil)
    cut.draft = String(repeating: "a", count: 600)
    _ = NoteEditorScreen(model: cut).body
    let failing = Self.editor(FailingJournalStore(), note: "Kept.")
    failing.draft = "Not saved."
    failing.requestSave()
    await failing.completeRequest()
    let failed = NoteEditorScreen(model: failing)
    _ = failed.body
    #expect(failed.failureLine == .noteSaveFailed)
    for model in [Self.editor(store, note: "Asked about the move."), cut, failing] {
      let size = try #require(Rendered.size(of: NoteEditorScreen(model: model), width: Self.width, height: 400))
      #expect(size == CGSize(width: Self.width, height: 400), "the editor scrolls, so it fills its sheet")
    }
  }

  /// The screen keeps the model it was given, so the draft survives the
  /// screen being rebuilt.
  @Test
  func `the editor keeps its model and reads the characters left as a sentence`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = Self.editor(store, note: "Asked about the move.")
    let screen = NoteEditorScreen(model: model)
    #expect(screen.editor === model)
    #expect(screen.remainingLine == JournalCopy.noteRemaining.counting(479))
  }

  /// A11Y-2: the editor's lines wrap rather than truncate. Real at
  /// `.accessibility5` on the watch legs only (`Rendered`).
  @Test
  func `the editor reflows at the largest text size`() async throws {
    let store = try await JournalModels.store(holding: [Self.noted])
    let model = Self.editor(store, note: "Asked about the move.")
    let size = try #require(Rendered.size(
      of: NoteEditorScreen(model: model).dynamicTypeSize(.accessibility5),
      width: Self.width,
      height: 400,
    ))
    #expect(size == CGSize(width: Self.width, height: 400), "the page scrolls rather than truncates")
  }

  /// The page's parts while choosing, through a confirmation and a failed
  /// delete. The parts are drawn, not the whole page: `ImageRenderer`
  /// cannot draw the page's NavigationStack on watchOS 27, where building
  /// its navigation controller off screen traps (CI run 49096224160).
  @Test
  func `the selection controls and the failure line lay out while choosing, confirming, and after a failed delete`(
  ) async throws {
    let entries = JournalModels.entries(3)
    let store = await JournalModels.gated(holding: entries)
    let model = try JournalModels.model(store)
    await model.load()
    let view = JournalView(model: model)
    _ = JournalSelectButton(model: model).body
    model.beginSelecting()
    _ = JournalSelectButton(model: model).body
    model.toggle(entries[0].id)
    _ = view.body
    _ = view.row(for: entries[0])
    model.requestDeleteSelected()
    _ = view.body
    #expect(model.failureLine(at: .control(.deleteSelected)) == nil, "no failure, no line")
    await store.failNextWrite()
    try model.confirm(#require(model.confirmation))
    await model.completeWrite()
    #expect(model.deleteFailure == .unavailable)
    _ = view.body
    #expect(model.failureLine(at: .control(.deleteSelected)) == .deleteFailed)
    #expect(Rendered.size(of: VStack { JournalDeleteAllFooter(model: model) }, width: Self.width) != nil)
    #expect(Rendered.size(of: JournalSelectionBar(model: model), width: Self.width) != nil)
  }

  /// A11Y-2 and UX-6: while choosing, Delete All, which is in the list, wraps
  /// rather than truncates at the largest text size, and a checkmarked row
  /// lays out dimmed in Always On. It, at `.accessibility5` and offered a
  /// quarter of the screen, is measured against its own words drawn as
  /// plain text at the same size and width: the same text engine lays out
  /// both, so they agree on every SDK and host, however that engine breaks
  /// a line, unless the control holds its words to fewer lines. Whether a
  /// word as short as Delete breaks at all is the engine's choice, not this
  /// view's (CI's SDK kept it whole where the Mac broke it), so the test
  /// never asks that a control wrap, only that it wraps as its words do.
  /// They are drawn in the plain button style because a Mac push button
  /// never wraps its title, whatever its text allows. The parts are drawn,
  /// not the whole page, whose NavigationStack `ImageRenderer` cannot draw
  /// on watchOS 27.
  @Test
  func `the selection controls reflow at the largest text size, and a chosen row lays out in Always On`(
  ) async throws {
    let entries = JournalModels.entries(3)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    model.beginSelecting()
    model.toggle(entries[1].id)
    let footer = JournalDeleteAllFooter(model: model)
    #expect(try Self.lines(of: footer.deleteAllControl) == Self.lines(of: Text(verbatim: JournalCopy.deleteAll.string)))
    let chosen = JournalRow(
      entry: entries[1],
      spokenTitle: entries[1].cardTitle,
      thumbnail: nil,
      time: "",
      selection: JournalRow.Selection(isSelecting: true, isSelected: true),
    )
    #expect(Rendered.size(of: chosen.environment(\.isLuminanceReduced, true), width: Self.width) != nil)
    #expect(model.confirmation == nil, "nothing is asked, or confirmed, by laying out")
  }

  /// The bar's first button says what it does next, in words and as an icon.
  @Test
  func `the bar offers Select All, then Deselect All`() async throws {
    let entries = JournalModels.entries(2)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    model.beginSelecting()
    let bar = JournalSelectionBar(model: model)
    #expect(bar.allCopy == .selectAll)
    #expect(bar.allSymbol == "checklist.checked")
    model.changeAll()
    await model.completeWrite()
    #expect(bar.allCopy == .deselectAll)
    #expect(bar.allSymbol == "checklist.unchecked")
  }

  /// A11Y-2: with every entry of a long journal chosen, the bar still fits the
  /// smallest watch at the largest text size. Real at `.accessibility5` on the
  /// watch legs only (`Rendered`).
  @Test
  func `the bar fits the smallest watch with 5,000 chosen at the largest text size`() async throws {
    let model = try await JournalModels.model(JournalModels.store(holding: JournalModels.entries(5000)))
    await model.load()
    model.beginSelecting()
    model.changeAll()
    await model.completeWrite()
    let bar = JournalSelectionBar(model: model).dynamicTypeSize(.accessibility5)
    #expect(try #require(Rendered.size(of: bar, width: Self.width)).width <= Self.width)
  }

  /// Tapping a row chooses it while choosing, else opens its detail.
  @Test
  func `a row's tap chooses while choosing and opens detail otherwise`() async throws {
    let entries = JournalModels.entries(2)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    let view = JournalView(model: model)
    view.tap(entries[0])
    #expect(model.path == [.entry(entries[0].id)])
    model.path = []
    model.beginSelecting()
    view.tap(entries[1])
    #expect(model.isSelected(entries[1].id))
    #expect(model.path.isEmpty)
  }

  /// The dialog shows while a confirmation waits, and a dismissal cancels
  /// it (ARCH-11).
  @Test
  func `the dialog follows the confirmation, and dismissing it cancels`() async throws {
    let entries = JournalModels.entries(2)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    let showing = JournalView(model: model).isConfirming
    #expect(!showing.wrappedValue)
    model.requestDelete(entries[0].id)
    #expect(showing.wrappedValue)
    showing.wrappedValue = true
    #expect(model.confirmation == .entry(entries[0].id))
    showing.wrappedValue = false
    #expect(model.confirmation == nil)
    #expect(model.write == nil, "a dismissal deletes nothing")
  }

  @Test
  func `detail offers Add Note or Edit Note, and both actions reach the model`() async throws {
    let entries = [Self.noted, JournalEntry.fixture(id: SequentialIDs.id(3), drawnAt: Date(timeIntervalSince1970: 1))]
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    model.open(Self.noted)
    let view = JournalView(model: model)
    let detail = try #require(view.detailView(for: .entry(Self.noted.id)))
    #expect(detail.noteActionCopy == .editNote)
    _ = detail.body
    detail.editNote()
    #expect(model.noteEditor?.entryID == Self.noted.id)
    detail.delete()
    #expect(model.confirmation == .entry(Self.noted.id))
    model.open(entries[1])
    #expect(try #require(view.detailView(for: .entry(entries[1].id))).noteActionCopy == .addNote)
  }

  @Test
  func `a chosen row shows a filled checkmark, an unchosen one an empty circle, and none when not choosing`() {
    let entry = JournalEntry.fixture()
    let chosen = JournalRow.Selection(isSelecting: true, isSelected: true)
    let notChosen = JournalRow.Selection(isSelecting: true, isSelected: false)
    #expect(JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: nil, time: "", selection: chosen)
      .selectionGlyph == "checkmark.circle.fill")
    #expect(JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: nil, time: "", selection: notChosen)
      .selectionGlyph == "circle")
    #expect(JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: nil, time: "").selectionGlyph == nil)
    #expect(JournalRow.Selection(isSelecting: false, isSelected: true) == .notChoosing)
    _ = JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: nil, time: "", selection: chosen).body
  }

  @Test
  func `the announcements read the lines the screen shows`() {
    #expect(JournalAnnouncement.saveFailed.copy == .noteSaveFailed)
    #expect(JournalAnnouncement.entryGone.copy == .noteEntryGone)
    #expect(JournalAnnouncement.deleteFailed.copy == .deleteFailed)
    #expect(JournalAnnouncement.countFailed.copy == .countFailed)
    #expect(JournalAnnouncement.selectAllFailed.copy == .selectAllFailed)
  }

  // MARK: Private

  /// About the width of the Journal on a 40 mm watch.
  private static let width = 160.0

  private static let noted = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    drawnAt: Date(timeIntervalSince1970: 60),
    note: "Asked about the move.",
  )

  /// The height `content` takes at the largest text size, in the plain
  /// button style, offered a quarter of the screen.
  private static func lines(of content: some View) throws -> Double {
    let drawn = content.buttonStyle(.plain).dynamicTypeSize(.accessibility5)
    return try #require(Rendered.size(of: drawn, width: width / 4)).height
  }

  /// What an editor here announces: nothing, since the views are what is
  /// tested.
  private static func ignore(_: JournalAnnouncement) {
    // The announcements are tested on the model.
  }

  /// What an editor here saves: nothing it reports.
  private static func ignore(_: JournalEntry) {
    // The saves are tested on the model.
  }

  private static func editor(_ store: any JournalStore, note: String?) -> NoteEditorModel {
    NoteEditorModel(store: store, entryID: noted.id, note: note, announce: ignore, onSaved: ignore)
  }
}
