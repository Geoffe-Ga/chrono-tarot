import DesignSystem
import SwiftUI

/// A small line of text on a deck's page or in About, which wraps and never truncates
/// (A11Y-2). Its identifier for UI tests is its key in the catalog, and
/// its page scrolls to it by its copy.
struct DeckPageLine: View {
  // MARK: Lifecycle

  /// The line `copy`, in `color`.
  init(_ copy: SettingsCopy, color: Color = Palette.secondaryText) {
    self.copy = copy
    self.color = color
  }

  // MARK: Internal

  var body: some View {
    copy.text
      .font(Typography.caption)
      .foregroundStyle(color)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityIdentifier(copy.rawValue)
      .revealed(as: copy)
  }

  // MARK: Private

  private let copy: SettingsCopy
  private let color: Color
}
