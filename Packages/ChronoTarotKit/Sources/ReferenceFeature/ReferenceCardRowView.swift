import DesignSystem
import SwiftUI
import TarotCore

/// A card's row: its thumbnail beside its name. VoiceOver reads the card's
/// spoken name as the row's label, so the thumbnail is not read.
struct ReferenceCardRowView: View {
  // MARK: Lifecycle

  /// A row for `row` that opens its card through `open`. It carries
  /// `identifier` for UI tests, or the row's own, `reference.card.<position>`.
  init(row: ReferenceCardRow, identifier: String? = nil, open: @escaping @MainActor (CardPosition) -> Void) {
    self.row = row
    self.identifier = identifier ?? row.identifier
    self.open = open
  }

  // MARK: Internal

  /// The card shown.
  let row: ReferenceCardRow

  /// The row's identifier for UI tests.
  let identifier: String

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
    // Read by the spoken name, so an untitled card is read by its position's
    // name rather than the numeral it shows (docs/SPEC.md 8.5).
    .accessibilityLabel(Text(verbatim: row.spokenName))
    .accessibilityIdentifier(identifier)
  }

  /// What a tap on the row does.
  func activate() {
    open(row.position)
  }
}
