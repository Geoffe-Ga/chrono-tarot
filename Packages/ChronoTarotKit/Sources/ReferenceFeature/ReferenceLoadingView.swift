import DesignSystem
import SwiftUI

/// Shown while the deck is read.
struct ReferenceLoadingView: View {
  var body: some View {
    VStack(spacing: Spacing.medium) {
      ProgressView()
      ReferenceCopy.loading
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
    }
    .accessibilityIdentifier("reference.loading")
  }
}
