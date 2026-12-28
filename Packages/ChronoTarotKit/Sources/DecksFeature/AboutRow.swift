import DesignSystem
import SwiftUI

/// The last row of Settings, which opens About (FR-SET-1). A chevron says it
/// leads on, as on a deck that opens its page.
struct AboutRow: View {
  /// Opens About.
  let open: () -> Void

  var body: some View {
    Button(action: open) {
      HStack(spacing: Spacing.medium) {
        SettingsCopy.aboutTitle
          .text
          .foregroundStyle(Palette.primaryText)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
        Image(systemName: "chevron.forward")
          .foregroundStyle(Palette.secondaryText)
          .accessibilityHidden(true)
      }
      .font(Typography.body)
    }
    .accessibilityIdentifier("settings.about")
  }
}
