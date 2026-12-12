import DesignSystem
import SwiftUI
import TarotCore

/// A card's row: its thumbnail beside its name. The thumbnail is hidden from
/// VoiceOver, which reads the name.
struct ReferenceCardRowView: View {
  /// The card shown.
  let row: ReferenceCardRow

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    Button(action: activate) {
      HStack(spacing: Spacing.medium) {
        CardFace(imageURL: row.thumbnailURL, aspectRatio: row.aspectRatio, isReversed: false)
          .frame(width: Spacing.rowThumbnail)
        Text(verbatim: row.name)
          .font(Typography.body)
          .foregroundStyle(Palette.primaryText)
      }
    }
    .accessibilityIdentifier(row.identifier)
  }

  /// What a tap on the row does.
  func activate() {
    open(row.position)
  }
}
