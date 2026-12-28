import DesignSystem
import SwiftUI

/// The deck could not be loaded: a heading, an explanation and Retry, in
/// place of the draw control (FR-DRAW-8). The warning colour is always
/// beside words (A11Y-4). Retry is the screen's primary action, so Double Tap
/// presses it while `answersDoubleTap` (assumed default on #30).
///
/// Where the page has room, the words and Retry stand together. Where it
/// does not, as on the 40 mm watches or at the largest text sizes, the words
/// scroll and Retry stays below them, on screen and tappable from the start,
/// so the explanation never truncates (A11Y-2) and Retry is never scrolled
/// out of reach (#175).
struct DeckFailedView: View {
  // MARK: Internal

  /// The screen as `DrawScreen` decided it: whether a Retry is loading the
  /// deck now, which disables Retry, and Retry's title.
  let screen: DeckFailedScreen

  /// Whether Double Tap presses Retry.
  let answersDoubleTap: Bool

  /// What Retry does.
  let retry: @MainActor () -> Void

  var body: some View {
    ViewThatFits(in: .vertical) {
      VStack(spacing: Spacing.medium) {
        words
        retryButton
      }
      VStack(spacing: Spacing.medium) {
        ScrollView { words }
        retryButton
      }
    }
  }

  // MARK: Private

  /// The heading and the explanation.
  private var words: some View {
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
        .foregroundStyle(Palette.onDeckSecondary)
        .accessibilityIdentifier("draw.deckFailedMessage")
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  /// Retry, disabled while a Retry runs.
  private var retryButton: some View {
    Button(action: retry) { screen.retryTitle.text.deckLabel(on: .backdrop) }
      .disabled(screen.isRetrying)
      .handGestureShortcut(.primaryAction, isEnabled: answersDoubleTap)
      .accessibilityHint(DrawCopy.retryHint.text)
      .accessibilityIdentifier("draw.retry")
  }
}
