import DesignSystem
import SwiftUI

/// Card detail (FR-DRAW-6): the art, the name, the orientation, the meaning
/// and keywords for that orientation, and the note action.
///
/// The keywords are plain text until #36 adds glass chips and shares one
/// detail view between Draw and Reference (owner ruling on #27). The note
/// action is disabled until notes arrive with #40.
struct CardDetailView: View {
  // MARK: Internal

  /// The card shown.
  let detail: CardDetail

  /// Closes detail and returns to the revealed card.
  let done: () -> Void

  /// The card's art, lying the way the card was drawn: a reversed card's
  /// turned a half turn, as the reveal left it, and still (owner ruling 3 on
  /// #29). The art is hidden from VoiceOver; the heading below reads the
  /// name and the orientation.
  var face: CardFace {
    CardFace(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio, isReversed: detail.isReversed)
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Spacing.medium) {
        doneAction
        face
          .frame(maxWidth: .infinity)
        heading
        meaning
        noteAction
      }
      .padding(Spacing.small)
    }
    .accessibilityIdentifier("draw.detail")
  }

  // MARK: Private

  /// Done, back to the revealed card. It is an inline button at the top of
  /// the content rather than a toolbar item: watchOS hosts a toolbar item in
  /// nested wrappers that each take its identifier, so it would not be one
  /// element to find or to focus.
  private var doneAction: some View {
    Button(action: done) { DrawCopy.detailDone.text }
      .accessibilityIdentifier("draw.detail.done")
  }

  /// The card's name and which way up it lies.
  private var heading: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: detail.name)
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("draw.detail.title")
      detail.orientationCopy
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
    }
  }

  /// The meaning and keywords for that orientation, never truncated.
  private var meaning: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: detail.meaning)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
      Text(verbatim: detail.keywordLine)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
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
