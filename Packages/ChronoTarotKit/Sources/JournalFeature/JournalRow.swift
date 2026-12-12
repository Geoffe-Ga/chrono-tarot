import DesignSystem
import Journal
import SwiftUI
import TarotCore

/// One saved draw in the list: the card's name and, when it was drawn
/// reversed, a "Reversed" label under the name (owner ruling 3 on #29).
struct JournalRow: View {
  let entry: JournalEntry

  /// Whether the row carries the "Reversed" label: a word under the name,
  /// so the orientation never rests on colour alone (A11Y-4).
  var showsReversedLabel: Bool {
    entry.orientation == .reversed
  }

  /// The orientation's line in JournalFeature's catalog.
  var orientationCopy: JournalCopy {
    Self.copy(for: entry.orientation)
  }

  /// VoiceOver's label for the entry: the card's name, its orientation and
  /// the deck's name as it was when drawn (A11Y-1, owner ruling 3 on #29),
  /// as Draw reads the card.
  var accessibilityLabel: String {
    accessibilityLabel(format: JournalCopy.entryLabel.string)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      Text(verbatim: entry.cardTitle)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityIdentifier("journal.entry")
      if showsReversedLabel {
        JournalCopy.reversed
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          // Read as part of the name's label, which already says reversed.
          .accessibilityHidden(true)
          .accessibilityIdentifier("journal.reversed")
      }
    }
  }

  /// The line that names `orientation`.
  static func copy(for orientation: Orientation) -> JournalCopy {
    switch orientation {
    case .upright: .upright
    case .reversed: .reversed
    }
  }

  /// The entry's label laid out by `format`, whose three placeholders take
  /// the card's name, its orientation and the deck's name, in that order.
  func accessibilityLabel(format: String) -> String {
    String(format: format, entry.cardTitle, orientationCopy.string, entry.deckName)
  }
}
