import DesignSystem
import SwiftUI

/// Card detail (FR-DRAW-6), on the detail page Draw shares with Reference
/// (owner ruling 4 on #27): the art beside the name and the orientation,
/// then the meaning for that orientation with its keywords as glass chips,
/// the note action, and Done.
///
/// Done sits at the foot, not above the art: there it would push the meaning
/// below the screen on the 40 mm watch (S1, owner ruling on #36,
/// 2026-12-12), and the sheet's own close button already sits at the top.
///
/// The note action is disabled until notes arrive with #40.
struct CardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: CardDetail

  /// Closes detail and returns to the revealed card.
  let done: () -> Void

  /// The card's art, lying the way the card was drawn: a reversed card's
  /// turned a half turn, as the reveal left it, and still (owner ruling 3 on
  /// #29). The art is hidden from VoiceOver; the heading beside it reads the
  /// name and the orientation.
  var art: CardDetailArt {
    CardDetailArt(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio, isReversed: detail.isReversed)
  }

  var body: some View {
    CardDetailPage(art: art) {
      heading
    } content: {
      CardMeaning(heading: nil, text: detail.meaning, keywords: detail.keywords)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("draw.detail.meaning")
      noteAction
      doneAction
    }
    .accessibilityIdentifier("draw.detail")
  }

  // MARK: Private

  /// Done, back to the revealed card. It is an inline button at the foot of
  /// the content rather than a toolbar item: watchOS hosts a toolbar item in
  /// nested wrappers that each take its identifier, so it would not be one
  /// element to find or to focus.
  private var doneAction: some View {
    Button(action: done) { DrawCopy.detailDone.text }
      .accessibilityIdentifier("draw.detail.done")
  }

  /// The card's name and which way up it lies.
  private var heading: some View {
    CardDetailHeading(details: [CardDetailHeadingDetail(detail.orientationCopy.text)]) {
      Text(verbatim: detail.name)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("draw.detail.title")
    }
  }

  /// The note action, disabled until #40 gives it something to do.
  private var noteAction: some View {
    Button {
      // Disabled, so this never runs. Notes arrive with #40.
    } label: {
      Label { DrawCopy.addNote.text } icon: { Image(systemName: "square.and.pencil") }
    }
    .disabled(true)
    .accessibilityHint(DrawCopy.addNoteHint.text)
    .accessibilityIdentifier("draw.detail.note")
  }
}
