import CoreFoundation
import Journal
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
    #expect(JournalRow(entry: Self.entry(.reversed)).showsReversedLabel)
    #expect(!JournalRow(entry: Self.entry(.upright)).showsReversedLabel)
  }

  @Test
  func `each orientation has its own line`() {
    #expect(JournalRow.copy(for: .upright) == .upright)
    #expect(JournalRow.copy(for: .reversed) == .reversed)
    #expect(JournalRow(entry: Self.entry(.reversed)).orientationCopy == .reversed)
    #expect(JournalRow(entry: Self.entry(.upright)).orientationCopy == .upright)
  }

  @Test
  func `a reversed entry reads to VoiceOver as its name, reversed, and its deck`() {
    let row = JournalRow(entry: Self.entry(.reversed))
    // The catalog's English format, given explicitly: the host's bundle
    // holds the catalog uncompiled, where the format would be its key. For
    // the same reason the orientation's `string` is its key here: these
    // tests pin which line is read and where, and JournalCopyTests pins the
    // English words.
    #expect(
      row.accessibilityLabel(format: "%1$@, %2$@, %3$@") == "The Fool, \(JournalCopy.reversed.string), Fixture Deck",
    )
    #expect(row.accessibilityLabel == row.accessibilityLabel(format: JournalCopy.entryLabel.string))
  }

  @Test
  func `an upright entry reads to VoiceOver as its name, upright, and its deck as it was when drawn`() {
    let row = JournalRow(entry: JournalEntry.fixture(orientation: .upright, deckName: "A Renamed Deck"))
    #expect(
      row.accessibilityLabel(format: "%1$@, %2$@, %3$@") == "The Fool, \(JournalCopy.upright.string), A Renamed Deck",
    )
  }

  /// The "Reversed" word is drawn, not only decided: a reversed row draws a
  /// line under the name that an upright row does not, so it stands taller
  /// (A11Y-4). On the Mac host the catalog is uncompiled and the line reads
  /// as its key, which still takes a line; the catalog test pins the words.
  @Test
  func `a reversed row draws a line under the name that an upright row does not`() throws {
    let reversed = try #require(Rendered.size(of: JournalRow(entry: Self.entry(.reversed)), width: Self.width))
    let upright = try #require(Rendered.size(of: JournalRow(entry: Self.entry(.upright)), width: Self.width))
    #expect(reversed.height > upright.height)
  }

  // MARK: Private

  /// About the width of a Journal row on a 40 mm watch.
  private static let width = 160.0

  /// The Fool, drawn lying `orientation`.
  private static func entry(_ orientation: Orientation) -> JournalEntry {
    JournalEntry.fixture(orientation: orientation)
  }
}
