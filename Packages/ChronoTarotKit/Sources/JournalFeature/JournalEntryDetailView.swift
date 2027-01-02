import DesignSystem
import Foundation
import Journal
import SwiftUI
import TarotCore

/// A saved draw's detail (FR-JRN-3), on the card detail page Draw and
/// Reference share (owner ruling 4 on #27): the art, lying as it was drawn,
/// beside the card's name, with "Reversed" under it when it was drawn
/// reversed and the deck's name; then the date and time of the draw, a card of
/// the day's moon-phase stamp (FR-DAY-4), the meaning as it was when drawn, and the note.
///
/// Everything it says comes from the entry's own snapshot, so an entry
/// whose deck is gone stays readable over a placeholder (FR-JRN-10).
/// VoiceOver reads the heading as the card's name, orientation and deck, as
/// the row does, and not the caption a second time (owner ruling 3 on #29).
/// The page scrolls and never truncates (A11Y-2). The note is
/// private, so it is hidden in Always On and once the app is left (NFR-8,
/// UX-6). Nothing here animates: the art lies as it was drawn from the
/// start.
///
/// Under the note, Add Note or Edit Note opens the note editor (FR-JRN-4),
/// and Delete Entry asks to delete the entry; the model decides what each
/// does (ARCH-12). A delete that fails leaves the page shown, and a line
/// under Delete Entry says so (FR-JRN-9).
struct JournalEntryDetailView: View {
  /// The entry shown.
  let detail: JournalEntryDetail

  /// Why the page's last delete failed, or `nil` if it did not.
  let failure: JournalCopy?

  /// Whether the art is open at the full width of the screen.
  @Binding var isArtOpen: Bool

  /// Opens the note editor on the entry.
  let editNote: () -> Void

  /// Asks to delete the entry.
  let delete: () -> Void

  /// The note action's title: Edit Note for an entry with a note, Add Note
  /// for one without.
  var noteActionCopy: JournalCopy {
    detail.note == nil ? .addNote : .editNote
  }

  /// The art, or its placeholder, as the page draws it.
  var art: CardDetailArt {
    detail.cardDetailArt(unavailableLabel: JournalCopy.artUnavailable.string)
  }

  /// The art at the full width of the screen, read as the heading is.
  var enlargement: CardArtEnlargement {
    CardArtEnlargement(
      isOpen: $isArtOpen,
      buttonLabel: JournalCopy.enlargeArt.string,
      cardLabel: detail.accessibilityLabel,
    )
  }

  /// The heading's line under the name: "Reversed" when the card was drawn
  /// reversed, then the deck's name. The name's label already reads both,
  /// so VoiceOver reads neither again.
  var headingDetails: [CardDetailHeadingDetail] {
    let orientation = detail.isReversed ? [CardDetailHeadingDetail(JournalCopy.reversed.text, isSpoken: false)] : []
    return orientation + [CardDetailHeadingDetail(Text(verbatim: detail.entry.deckName), isSpoken: false)]
  }

  var body: some View {
    CardDetailPage(art: art, enlargement: enlargement) { heading } content: { content }
      .accessibilityIdentifier("journal.detail")
  }

  /// The card's name, which VoiceOver reads as its name, orientation and
  /// deck, over the line that shows the orientation and deck.
  var heading: some View {
    CardDetailHeading(details: headingDetails) {
      Text(verbatim: detail.entry.cardTitle)
        .accessibilityLabel(Text(verbatim: detail.accessibilityLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("journal.detail.title")
    }
  }

  /// What the page shows under the heading: the date, the meaning, the note
  /// and the actions.
  @ViewBuilder
  var content: some View {
    Text(verbatim: detail.date)
      .font(Typography.caption)
      .foregroundStyle(Palette.secondaryText)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier("journal.detail.date")
    if let stamp = detail.stamp {
      MoonPhaseStamp(name: JournalCopy.moonPhase(stamp).text, symbolName: stamp.symbolName)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        // Read as part of the heading's label, which already says it.
        .accessibilityHidden(true)
        .accessibilityIdentifier("journal.detail.stamp")
    }
    CardMeaning(heading: JournalCopy.meaningHeading.text, text: detail.entry.meaning, keywords: [])
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("journal.detail.meaning")
    if let note = detail.note {
      JournalDetailNote(note: note)
    }
    Button(action: editNote) {
      Label { noteActionCopy.text } icon: { Image(systemName: "square.and.pencil") }
    }
    .accessibilityIdentifier("journal.detail.noteAction")
    Button(role: .destructive, action: delete) {
      Label { JournalCopy.deleteEntry.text } icon: { Image(systemName: "trash") }
    }
    .tint(Palette.destructive)
    .accessibilityIdentifier("journal.detail.delete")
    if let failure {
      failure
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("journal.detail.deleteFailed")
        .revealed(as: failure)
    }
  }

  /// What a preview's actions do: nothing, since a preview has no model.
  static func previewAction() {
    // A preview has no model to tell.
  }
}

#Preview("Entry detail, reversed, with a note, its deck gone") {
  let detail = JournalEntryDetail(
    entry: JournalEntry(
      id: UUID(),
      position: CardPosition.allCases[16],
      orientation: .reversed,
      drawnAt: Date(timeIntervalSince1970: 1_797_089_400),
      timeZoneID: "Asia/Tokyo",
      deckID: "gone",
      deckName: "A Deck No Longer Here",
      cardTitle: "The Tower",
      meaning: "Sudden change that clears the ground.",
      kind: .ordinary,
      note: "Asked about the move.",
    ),
    spokenTitle: "The Tower",
    date: "Dec 13, 2026 at 12:30 AM",
    art: .missing,
  )
  return NavigationStack {
    JournalEntryDetailView(
      detail: detail,
      failure: nil,
      isArtOpen: .constant(false),
      editNote: JournalEntryDetailView.previewAction,
      delete: JournalEntryDetailView.previewAction,
    )
  }
}
