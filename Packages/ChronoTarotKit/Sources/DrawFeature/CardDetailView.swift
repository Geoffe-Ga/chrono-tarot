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

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: Spacing.medium) {
          CardFace(imageURL: detail.imageURL, aspectRatio: detail.aspectRatio)
            .frame(maxWidth: .infinity)
          heading
          meaning
          noteAction
        }
        .padding(Spacing.small)
      }
      .accessibilityIdentifier("draw.detail")
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done", action: done)
            .accessibilityIdentifier("draw.detail.done")
        }
      }
    }
  }

  // MARK: Private

  /// The card's name and which way up it lies.
  private var heading: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: detail.name)
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.primaryText)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("draw.detail.title")
      Text(detail.orientationLabel)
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
    Button("Add Note", systemImage: "square.and.pencil") {
      // Disabled, so this never runs. Notes arrive with #40.
    }
    .disabled(true)
    .accessibilityHint(Text("Notes arrive in a later version"))
    .accessibilityIdentifier("draw.detail.note")
  }
}
