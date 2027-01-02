import Foundation
import Journal
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DesignSystem
@testable import JournalFeature

/// Entry detail's views: the page lays out every state of its art, the
/// "Reversed" caption is shown under the name but not read twice (owner
/// ruling 3 on #29), the note wraps and is hidden when redacted for privacy
/// (A11Y-2, NFR-8), and a gone deck's placeholder is read as gone
/// (FR-JRN-10, A11Y-1). The views' tasks are not run here: `ImageRenderer`
/// does not fire `task` dependably, so what they call is tested on the
/// model.
@MainActor
struct JournalEntryDetailViewTests {
  // MARK: Internal

  nonisolated static let url = URL(filePath: "/test/cards/major.16.heic")

  nonisolated static let tint = [
    DeckTint(red: 0x1B, green: 0x10, blue: 0x30),
    DeckTint(red: 0x3B, green: 0x2A, blue: 0x7A),
  ]

  @Test(arguments: [
    JournalEntryArt.finding,
    .missing,
    .found(CardDetailArt(imageURL: Self.url, aspectRatio: 0.6, isReversed: false, tint: Self.tint)),
  ])
  func `the detail page lays out every state of its art, with or without a note`(art: JournalEntryArt) throws {
    for note in [nil, "A quiet morning."] {
      let view = Self.page(Self.detail(.reversed, note: note, art: art))
      _ = view.body
      // The page scrolls, so it fills the screen it is given, whatever it
      // holds.
      let size = try #require(Rendered.size(of: view, width: Self.width, height: 400))
      #expect(size == CGSize(width: Self.width, height: 400))
    }
  }

  @Test
  func `art still being found is a plain placeholder, decorative, in a tall card's proportions`() {
    let art = Self.page(Self.detail(.reversed, art: .finding)).art
    #expect(art == .placeholder(aspectRatio: 11.0 / 19.0, isReversed: true, tint: [], unavailableLabel: nil))
    let upright = Self.page(Self.detail(.upright, art: .finding)).art
    #expect(!upright.isReversed, "an upright entry's placeholder lies upright")
  }

  @Test
  func `a found deck's art is the card's image, lying as drawn, in the deck's colours`() {
    let art = Self.page(Self.detail(
      .upright,
      art: .found(CardDetailArt(imageURL: Self.url, aspectRatio: 0.6, isReversed: false, tint: Self.tint)),
    ))
    .art
    // Read as unavailable if its image cannot be decoded (FR-JRN-10).
    #expect(art == CardDetailArt(
      imageURL: Self.url,
      aspectRatio: 0.6,
      isReversed: false,
      tint: Self.tint,
      unavailableLabel: JournalCopy.artUnavailable.string,
    ))
  }

  @Test
  func `a gone deck's art is a plain placeholder read as unavailable`() {
    let upright = Self.page(Self.detail(.upright, art: .missing)).art
    #expect(!upright.isReversed, "an upright entry's placeholder lies upright")
    let art = Self.page(Self.detail(.reversed, art: .missing)).art
    #expect(art == .placeholder(
      aspectRatio: 11.0 / 19.0,
      isReversed: true,
      tint: [],
      unavailableLabel: JournalCopy.artUnavailable.string,
    ))
  }

  /// AC-B, AC-C: a reversed entry shows "Reversed" and its deck under the
  /// name, and an upright one only its deck. Neither is read: the name's
  /// label already reads the name, orientation and deck, so the line is
  /// hidden from VoiceOver.
  @Test
  func `the line under the name shows Reversed only when reversed, and is never read`() {
    let reversed = Self.page(Self.detail(.reversed)).headingDetails
    let upright = Self.page(Self.detail(.upright)).headingDetails
    #expect(reversed.count == 2)
    #expect(upright.count == 1)
    #expect(reversed.allSatisfy { !$0.isSpoken })
    #expect(upright.allSatisfy { !$0.isSpoken })
  }

  /// FR-DAY-4: a card of the day's detail draws its stamp under the date,
  /// and its heading's label reads it.
  @Test
  func `a card of the day's detail draws its stamp and reads it`() throws {
    let plain = Self.detail(.upright)
    var stamped = plain
    stamped.stamp = .firstQuarter
    #expect(try Self.assembled(stamped).height > Self.assembled(plain).height)
    let label = stamped.accessibilityLabel(format: "%1$@, %2$@, %3$@, card of the day, %4$@")
    #expect(label.hasSuffix(", card of the day, \(JournalCopy.firstQuarter.string)"))
    #expect(stamped.accessibilityLabel == stamped.accessibilityLabel(format: JournalCopy.dailyEntryLabel.string))
    #expect(plain.accessibilityLabel == plain.accessibilityLabel(format: JournalCopy.entryLabel.string))
  }

  /// The caption is drawn, not only decided: a reversed entry's heading
  /// line draws other pixels than an upright one's.
  @Test
  func `a reversed entry's heading draws its caption`() throws {
    let reversed = try Self.pixels(Self.heading(.reversed))
    let upright = try Self.pixels(Self.heading(.upright))
    #expect(reversed != upright)
  }

  /// A11Y-2: the note wraps rather than truncates. Real at `.accessibility5`
  /// on the watch legs only (`Rendered`).
  @Test
  func `a long note wraps onto more lines`() throws {
    let short = try #require(Rendered.size(
      of: JournalDetailNote(note: "Yes.").dynamicTypeSize(.accessibility5),
      width: Self.width,
    ))
    let long = try #require(Rendered.size(
      of: JournalDetailNote(note: Self.longWords).dynamicTypeSize(.accessibility5),
      width: Self.width,
    ))
    #expect(long.height > short.height)
  }

  /// A11Y-2 (re: #190): the whole detail, its art and heading over its
  /// date, meaning, note, actions and failure line, at the largest text
  /// size on the 40 mm watch. It never spreads past the screen's width, and
  /// longer words in any part make it taller, so none is cut short. The
  /// column the page scrolls is drawn, since `ImageRenderer` draws a scroll
  /// view at the height it is offered. Real at `.accessibility5` on the
  /// watch legs only (`Rendered`).
  @Test
  func `the whole detail reflows at the largest text size on the smallest watch`() throws {
    let plain = try Self.assembled(Self.detail(.reversed, note: "Yes."))
    #expect(Double(plain.width) == Self.width)
    let longNote = try Self.assembled(Self.detail(.reversed, note: Self.longWords))
    let longMeaning = try Self.assembled(Self.detail(.reversed, note: "Yes.", meaning: Self.longWords))
    let longDate = try Self.assembled(Self.detail(.reversed, note: "Yes.", date: Self.longWords))
    let longTitle = try Self.assembled(Self.detail(.reversed, note: "Yes.", cardTitle: Self.longWords))
    for long in [longNote, longMeaning, longDate, longTitle] {
      #expect(Double(long.width) == Self.width)
      #expect(long.height > plain.height)
    }
    let failed = try Self.assembled(Self.detail(.reversed, note: "Yes."), failure: .deleteFailed)
    #expect(Double(failed.width) == Self.width)
    #expect(failed.height > plain.height, "the failure line is drawn under the actions")
    let noNote = try Self.assembled(Self.detail(.reversed))
    #expect(noNote.height < plain.height, "an entry with no note draws no note section")
  }

  /// NFR-8, UX-6: the system hides what is marked private in Always On, and
  /// the app hides the note once it is left (re: #199). Either way the note
  /// draws differently.
  @Test
  func `the note is hidden in Always On and once the app is left`() throws {
    let note = JournalDetailNote(note: "A private thought.")
    #expect(try Self.pixels(note.redacted(reason: .privacy)) != Self.pixels(note))
    #expect(try Self.pixels(note, in: .background) != Self.pixels(note))
  }

  @Test
  func `the journal view pushes an entry's detail, and nothing for an entry no longer loaded`() async throws {
    let entries = JournalModels.entries(2)
    let model = try await JournalModels.model(JournalModels.store(holding: entries))
    await model.load()
    let entry = try #require(model.entries.first)
    model.open(entry)
    let view = JournalView(model: model)
    _ = view.body
    _ = view.list
    _ = view.destination(for: .entry(entry.id))
    let page = try #require(view.detailView(for: .entry(entry.id)))
    #expect(page.detail.entry == entry)
    #expect(view.detailView(for: .entry(SequentialIDs.id(999))) == nil)
  }

  /// ARCH-8: the detail page looks up its art in a task keyed on its entry,
  /// which `ImageRenderer` does not run, so the view's source is checked for
  /// it, as a line of its own.
  @Test
  func `the detail page looks up its art while it shows`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/JournalFeature/JournalView.swift")
    #expect(lines.contains(".task(id: id) { await model.findArt(forDetail: id) }"))
  }

  // MARK: Private

  /// About the width of the Journal on a 40 mm watch.
  private static let width = 160.0

  /// Words enough to need several lines at the page's width.
  private static let longWords = "Asked about the move, and the card came up reversed, which felt like a warning"

  /// The detail page of `detail`, whose actions do nothing: what they do is
  /// tested on the model.
  private static func page(_ detail: JournalEntryDetail, failure: JournalCopy? = nil) -> JournalEntryDetailView {
    JournalEntryDetailView(
      detail: detail,
      failure: failure,
      isArtOpen: .constant(false),
      editNote: JournalEntryDetailView.previewAction,
      delete: JournalEntryDetailView.previewAction,
    )
  }

  /// The size of all `detail`'s page scrolls, at `.accessibility5` and the
  /// smallest watch's width, in the plain button style, since a Mac push
  /// button never wraps its title.
  private static func assembled(_ detail: JournalEntryDetail, failure: JournalCopy? = nil) throws -> CGSize {
    let page = page(detail, failure: failure)
    let column = CardDetailColumn(
      face: FlippableCardFace(art: page.art),
      aspectRatio: page.art.aspectRatio,
      visibleHeight: 142,
      firstLine: CardDetailMetrics.firstMeaningLine,
      heading: page.heading,
      content: page.content,
    )
    return try #require(Rendered.size(
      of: column.buttonStyle(.plain).dynamicTypeSize(.accessibility5),
      width: width,
    ))
  }

  /// The detail of The Tower, drawn lying `orientation`, with `note`.
  private static func detail(
    _ orientation: Orientation,
    note: String? = nil,
    art: JournalEntryArt = .finding,
    cardTitle: String = "The Tower",
    meaning: String = "Sudden change.",
    date: String = "Dec 13, 2026 at 12:30 AM",
  ) -> JournalEntryDetail {
    JournalEntryDetail(
      entry: JournalEntry.fixture(orientation: orientation, cardTitle: cardTitle, meaning: meaning, note: note),
      spokenTitle: cardTitle,
      date: date,
      art: art,
    )
  }

  /// The heading of The Tower drawn lying `orientation`.
  private static func heading(_ orientation: Orientation) -> some View {
    CardDetailHeading(
      details: page(detail(orientation))
        .headingDetails,
    ) {
      Text(verbatim: "The Tower")
    }
  }

  /// The pixels `view` draws at the page's width while the app is in `phase`.
  private static func pixels(_ view: some View, in phase: ScenePhase = .active) throws -> Data {
    let renderer = ImageRenderer(content: view.frame(width: width).environment(\.scenePhase, phase))
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
