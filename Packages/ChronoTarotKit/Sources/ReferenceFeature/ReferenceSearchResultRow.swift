import DesignSystem
import SwiftUI
import TarotCore

/// A card search found: its thumbnail beside its name, with its group's name
/// under it. VoiceOver reads the name and the group as one label; the
/// thumbnail is hidden from it.
struct ReferenceSearchResultRow: View {
  /// The card shown.
  let result: ReferenceSearchResult

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    Button(action: activate) {
      HStack(spacing: Spacing.medium) {
        CardFace(imageURL: result.thumbnailURL, aspectRatio: result.aspectRatio, isReversed: false)
          .frame(width: Spacing.rowThumbnail)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: Spacing.small) {
          Text(verbatim: result.name)
            .font(Typography.body)
            .foregroundStyle(Palette.primaryText)
          Text(verbatim: result.groupName)
            .font(Typography.caption)
            .foregroundStyle(Palette.secondaryText)
        }
      }
    }
    .accessibilityLabel(Text(verbatim: result.accessibilityLabel))
    .accessibilityIdentifier(result.identifier)
  }

  /// What a tap on the row does.
  func activate() {
    open(result.position)
  }
}
