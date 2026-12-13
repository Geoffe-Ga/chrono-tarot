import DesignSystem
import Foundation
import Journal
import SwiftUI
import TarotCore

/// A saved draw's detail (FR-JRN-3), on the card detail page Draw and
/// Reference share (owner ruling 4 on #27): the art, lying as it was drawn,
/// beside the card's name, with "Reversed" under it when it was drawn
/// reversed and the deck's name; then the date and time of the draw, the
/// meaning as it was when drawn, and the note.
///
/// Everything it says comes from the entry's own snapshot, so an entry
/// whose deck is gone stays readable over a placeholder (FR-JRN-10).
/// VoiceOver reads the heading as the card's name, orientation and deck, as
/// the row does, and not the caption a second time (owner ruling 3 on #29).
/// The page scrolls and never truncates (A11Y-2). The note is marked
/// private, so the system hides it in Always On and the app switcher (NFR-8,
/// UX-6). Nothing here animates: the art lies as it was drawn from the
/// start.
struct JournalEntryDetailView: View {
  // MARK: Internal

  /// The entry shown.
  let detail: JournalEntryDetail

  /// The art, or its placeholder, as the page draws it.
  var art: CardDetailArt {
    detail.cardDetailArt(unavailableLabel: JournalCopy.artUnavailable.string)
  }

  /// The heading's line under the name: "Reversed" when the card was drawn
  /// reversed, then the deck's name. The name's label already reads both,
  /// so VoiceOver reads neither again.
  var headingDetails: [CardDetailHeadingDetail] {
    let orientation = detail.isReversed ? [CardDetailHeadingDetail(JournalCopy.reversed.text, isSpoken: false)] : []
    return orientation + [CardDetailHeadingDetail(Text(verbatim: detail.entry.deckName), isSpoken: false)]
  }

  var body: some View {
    CardDetailPage(art: art) {
      heading
    } content: {
      Text(verbatim: detail.date)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("journal.detail.date")
      CardMeaning(heading: JournalCopy.meaningHeading.text, text: detail.entry.meaning, keywords: [])
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journal.detail.meaning")
      if let note = detail.note {
        JournalDetailNote(note: note)
      }
    }
    .accessibilityIdentifier("journal.detail")
  }

  // MARK: Private

  /// The card's name, which VoiceOver reads as its name, orientation and
  /// deck, over the line that shows the orientation and deck.
  private var heading: some View {
    CardDetailHeading(details: headingDetails) {
      Text(verbatim: detail.entry.cardTitle)
        .accessibilityLabel(Text(verbatim: detail.accessibilityLabel))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("journal.detail.title")
    }
  }
}

#Preview("Entry detail, reversed, with a note, its deck gone") {
  NavigationStack {
    JournalEntryDetailView(detail: JournalEntryDetail(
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
      date: "Dec 13, 2026 at 12:30 AM",
      art: .missing,
    ))
  }
}
