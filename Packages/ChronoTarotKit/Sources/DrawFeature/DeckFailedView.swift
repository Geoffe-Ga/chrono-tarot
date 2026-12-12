import DesignSystem
import SwiftUI

/// The deck could not be loaded: a heading, an explanation and Retry, in
/// place of the draw control (FR-DRAW-8). It scrolls, so the explanation
/// never truncates at the largest text size (A11Y-2), and the warning colour
/// is always beside words (A11Y-4). Retry is the screen's primary action, so
/// Double Tap presses it while `answersDoubleTap` (assumed default on #30).
struct DeckFailedView: View {
  /// The screen as `DrawScreen` decided it: whether a Retry is loading the
  /// deck now, which disables Retry, and Retry's title.
  let screen: DeckFailedScreen

  /// Whether Double Tap presses Retry.
  let answersDoubleTap: Bool

  /// What Retry does.
  let retry: @MainActor () -> Void

  var body: some View {
    ScrollView {
      VStack(spacing: Spacing.medium) {
        DrawCopy.deckFailedTitle
          .text
          .font(Typography.heading)
          .foregroundStyle(Palette.warning)
          .accessibilityAddTraits(.isHeader)
          .accessibilityIdentifier("draw.deckFailed")
        DrawCopy.deckFailedMessage
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("draw.deckFailedMessage")
        Button(action: retry) { screen.retryTitle.text }
          .disabled(screen.isRetrying)
          .handGestureShortcut(.primaryAction, isEnabled: answersDoubleTap)
          .accessibilityHint(DrawCopy.retryHint.text)
          .accessibilityIdentifier("draw.retry")
      }
    }
  }
}
