import Foundation
import Journal
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import JournalFeature

/// A Journal row shows which way up the card was drawn (owner ruling 3 on
/// #29, FR-JRN-1): a reversed entry carries a "Reversed" label under its
/// name, and VoiceOver reads the name and then the orientation (A11Y-1). The
/// label is a word, never colour alone (A11Y-4).
@MainActor
struct JournalRowTests {
  // MARK: Internal

  @Test
  func `a reversed entry shows the Reversed label and an upright entry shows none`() {
    #expect(Self.row(Self.entry(.reversed)).showsReversedLabel)
    #expect(!Self.row(Self.entry(.upright)).showsReversedLabel)
  }

  @Test
  func `each orientation has its own line`() {
    #expect(JournalRow.copy(for: .upright) == .upright)
    #expect(JournalRow.copy(for: .reversed) == .reversed)
    #expect(Self.row(Self.entry(.reversed)).orientationCopy == .reversed)
    #expect(Self.row(Self.entry(.upright)).orientationCopy == .upright)
  }

  @Test
  func `a reversed entry reads to VoiceOver as its name, reversed, and its deck`() {
    let row = Self.row(Self.entry(.reversed))
    // The catalog's English format, given explicitly: Xcode 26.3
    // leaves the catalog uncompiled on the Mac, where the format would be its
    // key. For the same reason the orientation's `string` is its key there:
    // these tests pin which line is read and where, and JournalCopyTests pins the
    // English words.
    #expect(
      row.accessibilityLabel(format: "%1$@, %2$@, %3$@") == "The Fool, \(JournalCopy.reversed.string), Fixture Deck",
    )
    #expect(row.accessibilityLabel == row.accessibilityLabel(format: JournalCopy.entryLabel.string))
  }

  /// FR-DAY-4: a card of the day's row draws its moon-phase stamp and
  /// VoiceOver reads it; an ordinary row draws and reads none.
  @Test
  func `a card of the day's row draws its stamp on a line of its own and reads it`() throws {
    let entry = JournalEntry.fixture(cardTitle: Self.longWords, kind: .daily)
    var stamped = Self.row(entry)
    stamped.stamp = .lastQuarter
    let label = stamped.accessibilityLabel(format: "%1$@, %2$@, %3$@, card of the day, %4$@")
    #expect(label == "\(Self.longWords), \(JournalCopy.upright.string), Fixture Deck, card of the day, "
      + JournalCopy.lastQuarter.string)
    #expect(stamped.accessibilityLabel == stamped.accessibilityLabel(format: JournalCopy.dailyEntryLabel.string))
    let plain = try #require(Rendered.size(of: Self.row(entry), width: Self.width))
    let drawn = try #require(Rendered.size(of: stamped, width: Self.width))
    #expect(drawn.height > plain.height)
  }

  @Test
  func `an upright entry reads to VoiceOver as its name, upright, and its deck as it was when drawn`() {
    let row = Self.row(JournalEntry.fixture(orientation: .upright, deckName: "A Renamed Deck"))
    #expect(
      row.accessibilityLabel(format: "%1$@, %2$@, %3$@") == "The Fool, \(JournalCopy.upright.string), A Renamed Deck",
    )
  }

  /// The "Reversed" word is drawn, not only decided: a reversed row draws a
  /// line under the name that an upright row does not, so it stands taller
  /// (A11Y-4). On the Mac, Xcode 26.3 leaves the catalog uncompiled and the
  /// line reads as its key, which still takes a line; the catalog test pins
  /// the words.
  /// The name is long, so the text, not the thumbnail beside it, sets the
  /// row's height whatever the platform's fonts.
  @Test
  func `a reversed row draws a line under the name that an upright row does not`() throws {
    let reversed = JournalEntry.fixture(orientation: .reversed, cardTitle: Self.longWords)
    let upright = JournalEntry.fixture(orientation: .upright, cardTitle: Self.longWords)
    let reversedSize = try #require(Rendered.size(of: Self.row(reversed), width: Self.width))
    let uprightSize = try #require(Rendered.size(of: Self.row(upright), width: Self.width))
    #expect(reversedSize.height > uprightSize.height)
  }

  @Test(arguments: [
    (nil, nil),
    ("", nil),
    (" \n\t ", nil),
    ("  A good day.\n", "A good day."),
    ("Two\nlines", "Two\nlines"),
  ])
  func `the note's preview is its words without the blank space around them, or nothing`(
    note: String?,
    preview: String?,
  ) {
    #expect(Self.row(JournalEntry.fixture(note: note)).notePreview == preview)
  }

  /// A11Y-2: the name wraps rather than truncates, and the note's preview is
  /// the one line that may be cut short: a long note takes no more room than
  /// a short one. Measured at `.accessibility5`, which is real on the watch
  /// legs only (`Rendered`); on the Mac host the same layout is checked at
  /// the default size.
  @Test
  func `a long name wraps onto more lines, and a note's preview takes one line however long`() throws {
    let short = try Self.measure(JournalEntry.fixture(cardTitle: "Sun"))
    let long = try Self.measure(JournalEntry.fixture(cardTitle: Self.longWords))
    let shortNote = try Self.measure(JournalEntry.fixture(cardTitle: Self.longWords, note: "Yes."))
    let longNote = try Self.measure(JournalEntry.fixture(cardTitle: Self.longWords, note: Self.longWords))
    #expect(long.height > short.height, "the name wraps rather than truncates")
    // Under a long name, so the text, not the thumbnail, sets the height.
    #expect(shortNote.height > long.height, "a note adds a line")
    #expect(longNote.height == shortNote.height, "the preview is one line, however long the note")
  }

  /// NFR-8, UX-6: the system hides what is marked private in Always On, and
  /// the app hides it once it is left (re: #199). Either way a row with a
  /// note draws differently, and a row with none draws exactly the same: the
  /// note's preview, and only it, is hidden.
  @Test
  func `only the note's preview is hidden in Always On and once the app is left`() throws {
    let noted = JournalEntry.fixture(note: "A private thought.")
    let plain = JournalEntry.fixture()
    #expect(try Self.pixels(noted, redacted: true) != Self.pixels(noted))
    #expect(try Self.pixels(plain, redacted: true) == Self.pixels(plain))
    #expect(try Self.pixels(noted, in: .background) != Self.pixels(noted))
    #expect(try Self.pixels(plain, in: .background) == Self.pixels(plain))
  }

  /// UX-6, Reduce Motion: the Journal adds no animation, so there is none
  /// to turn off.
  @Test
  func `nothing in the Journal animates`() throws {
    let directory = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/JournalFeature")
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
    let sources = names.filter { $0.hasSuffix(".swift") }
    #expect(sources.contains("JournalRow.swift"))
    for name in sources {
      let source = try String(contentsOf: directory.appending(path: name), encoding: .utf8)
      for motion in [".animation(", "withAnimation", ".transition(", "matchedGeometryEffect"] {
        #expect(!source.contains(motion), "\(name) uses \(motion)")
      }
    }
  }

  // MARK: Private

  /// About the width of a Journal row on a 40 mm watch.
  private static let width = 160.0

  /// A time, as the model formats one.
  private static let time = "12:30 AM"

  /// Words enough to need several lines at the row's width.
  private static let longWords = "The Queen of Pentacles, seated in a garden of roses under an arch of leaves"

  /// The Fool, drawn lying `orientation`.
  private static func entry(_ orientation: Orientation) -> JournalEntry {
    JournalEntry.fixture(orientation: orientation)
  }

  /// `entry`'s row, with no thumbnail and a fixed time.
  private static func row(_ entry: JournalEntry) -> JournalRow {
    JournalRow(entry: entry, spokenTitle: entry.cardTitle, thumbnail: nil, time: time)
  }

  /// The size of `entry`'s row at the largest text size, at the row's width.
  private static func measure(_ entry: JournalEntry) throws -> CGSize {
    try #require(Rendered.size(of: row(entry).dynamicTypeSize(.accessibility5), width: width))
  }

  /// The pixels `entry`'s row draws while the app is in `phase`, redacted for
  /// privacy or not.
  private static func pixels(
    _ entry: JournalEntry,
    redacted: Bool = false,
    in phase: ScenePhase = .active,
  ) throws -> Data {
    let view = row(entry)
      .redacted(reason: redacted ? .privacy : [])
      .environment(\.scenePhase, phase)
      .frame(width: width)
    let renderer = ImageRenderer(content: view)
    let image = try #require(renderer.cgImage)
    return try #require(image.dataProvider?.data as Data?)
  }
}
