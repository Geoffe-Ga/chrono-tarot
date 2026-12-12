import DesignSystem
import SwiftUI
import TarotCore

/// The cards last viewed, most recent first, at the top of Reference's first
/// page (FR-REF-6), under a heading VoiceOver reads as one. Each row is a
/// card's row as a group lists it, and opens the same detail. With no card
/// viewed there is no section, not an empty one.
struct ReferenceRecentsSection: View {
  /// The cards, most recent first.
  let rows: [ReferenceCardRow]

  /// Opens a card's detail.
  let open: @MainActor (CardPosition) -> Void

  var body: some View {
    if !rows.isEmpty {
      Section {
        ForEach(rows) { ReferenceCardRowView(row: $0, identifier: Self.identifier(for: $0), open: open) }
      } header: {
        ReferenceCopy.recentsHeader
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityAddTraits(.isHeader)
      }
      .accessibilityIdentifier("reference.recents")
    }
  }

  /// A recent row's identifier for UI tests, `reference.recent.<position>`,
  /// so it is never mistaken for the same card's row in its group.
  static func identifier(for row: ReferenceCardRow) -> String {
    "reference.recent.\(row.position.rawValue)"
  }
}
