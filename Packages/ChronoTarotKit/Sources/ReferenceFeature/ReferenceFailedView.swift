import DesignSystem
import SwiftUI

/// The deck could not be read: a heading, an explanation and Retry. It
/// scrolls, so the explanation never truncates (A11Y-2), and the warning
/// colour is always beside words (A11Y-4). Retry answers no Double Tap: on
/// Reference, Double Tap does nothing (UX-3).
struct ReferenceFailedView: View {
  /// What Retry does.
  let retry: @MainActor () -> Void

  var body: some View {
    ScrollView {
      VStack(spacing: Spacing.medium) {
        ReferenceCopy.failedTitle
          .text
          .font(Typography.heading)
          .foregroundStyle(Palette.warning)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("reference.failed")
        ReferenceCopy.failedMessage
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
        Button(action: retry) { ReferenceCopy.retry.text }
          .accessibilityHint(ReferenceCopy.retryHint.text)
          .accessibilityIdentifier("reference.retry")
      }
    }
  }
}
