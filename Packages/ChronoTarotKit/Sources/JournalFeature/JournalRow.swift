import DesignSystem
import Journal
import SwiftUI
import TarotCore

/// One saved draw in the list (FR-JRN-1): the card's thumbnail beside its
/// name, a "Reversed" label under the name when it was drawn reversed (owner
/// ruling 3 on #29), the time of the draw, and the start of its note.
///
/// VoiceOver reads the name, orientation and deck as the row's label and the
/// time as its value. The thumbnail is hidden from it. The note's preview is
/// marked private, so the system hides it in Always On and the app switcher
/// (NFR-8, UX-6). Nothing in the row animates.
struct JournalRow: View {
  // MARK: Internal

  let entry: JournalEntry

  /// The card's thumbnail, or `nil` to show a placeholder of its size.
  let thumbnail: JournalThumbnail?

  /// The time of the draw, formatted for the locale in the zone it was
  /// drawn in.
  let time: String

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

  /// The start of the note, shown on one line under the row, or `nil` if
  /// the entry has no note or only blank space.
  var notePreview: String? {
    guard let note = entry.note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else {
      return nil
    }

    return note
  }

  var body: some View {
    HStack(alignment: .top, spacing: Spacing.medium) {
      art
        .frame(width: Spacing.rowThumbnail)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: .zero) {
        name
        if showsReversedLabel {
          JournalCopy.reversed
            .text
            .font(Typography.caption)
            .foregroundStyle(Palette.secondaryText)
            // Read as part of the name's label, which already says reversed.
            .accessibilityHidden(true)
            .accessibilityIdentifier("journal.reversed")
        }
        Text(verbatim: time)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          // Read as the name's value.
          .accessibilityHidden(true)
        if let notePreview {
          Text(verbatim: notePreview)
            .font(Typography.caption)
            .foregroundStyle(Palette.secondaryText)
            // A preview, so the one line that may be cut short (A11Y-2).
            .lineLimit(1)
            .privacySensitive()
            .accessibilityIdentifier("journal.note")
        }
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

  // MARK: Private

  /// The card's name, which VoiceOver reads as the row: the name,
  /// orientation and deck as its label, and the time as its value.
  private var name: some View {
    Text(verbatim: entry.cardTitle)
      .font(Typography.body)
      .foregroundStyle(Palette.primaryText)
      .accessibilityLabel(Text(verbatim: accessibilityLabel))
      .accessibilityValue(Text(verbatim: time))
      .accessibilityIdentifier("journal.entry")
  }

  /// The thumbnail, or a placeholder of its size when the deck is gone.
  @ViewBuilder
  private var art: some View {
    if let thumbnail {
      // Lying as it was drawn, as the entry records it (FR-DRAW-4).
      CardFace(imageURL: thumbnail.url, aspectRatio: thumbnail.aspectRatio, isReversed: showsReversedLabel)
    } else {
      RoundedRectangle(cornerRadius: Corner.card)
        .fill(Palette.cardPlaceholder)
        .aspectRatio(JournalThumbnail.placeholderAspectRatio, contentMode: .fit)
    }
  }
}
