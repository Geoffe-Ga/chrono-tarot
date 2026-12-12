import DesignSystem
import SwiftUI
import TarotCore

/// A group's row: its name, and how many cards it holds, read by VoiceOver
/// as one element.
struct ReferenceGroupRow: View {
  // MARK: Internal

  /// The group shown.
  let group: ReferenceGroup

  /// Opens a group's cards.
  let open: @MainActor (CardGroup) -> Void

  var body: some View {
    Button(action: activate) { label }
      .accessibilityIdentifier(group.identifier)
  }

  /// What a tap on the row does.
  func activate() {
    open(group.group)
  }

  // MARK: Private

  private var label: some View {
    VStack(alignment: .leading, spacing: Spacing.small) {
      Text(verbatim: group.name)
        .font(Typography.body)
        .foregroundStyle(Palette.primaryText)
      Text(verbatim: group.countLine)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
    }
  }
}
