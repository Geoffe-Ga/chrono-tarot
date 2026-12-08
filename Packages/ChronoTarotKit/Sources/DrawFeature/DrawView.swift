import DesignSystem
public import SwiftUI

/// The Draw area: the deck's name, the card on show, and the draw control, or,
/// when the deck cannot be loaded, a screen that says so with a Retry.
///
/// A placeholder layout for the tracer. The reveal, the glass orb and the card
/// art arrive in Epic 3. Every word comes from DrawFeature's String Catalog
/// through `DrawCopy` (NFR-7).
public struct DrawView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: DrawModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    // The tasks hang on this stack, not on the switch inside it. SwiftUI
    // gives a modifier on a conditional view to each branch, so a deck that
    // failed, which swaps the draw screen for the failure screen, would
    // count as a new appearance and silently load the deck again.
    ZStack { content(DrawScreen(model: model).content) }
      .padding(Spacing.small)
      // The draw runs in the view's task, so it is structured (ARCH-8). The
      // task restarts when a request arrives, and returns at once when there
      // is none.
      .task(id: model.isDrawing) { await model.completeRequestedDraw() }
      // The deck loads when the area appears, so its name, or its failure,
      // shows before the first tap, and again after each Retry, which
      // changes the attempt (FR-DRAW-1, FR-DRAW-8).
      .task(id: model.deckLoadAttempt) { await model.loadDeck() }
  }

  // MARK: Private

  private let model: DrawModel

  @ViewBuilder
  private func content(_ content: DrawScreen.Content) -> some View {
    switch content {
    case let .draw(deckName, showsNotSaved):
      draw(deckName: deckName, showsNotSaved: showsNotSaved)
    case let .deckFailed(isRetrying):
      deckFailed(isRetrying: isRetrying)
    }
  }

  private func draw(deckName: String?, showsNotSaved: Bool) -> some View {
    VStack(spacing: Spacing.medium) {
      if let deckName {
        Text(verbatim: deckName)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("draw.deckName")
      }
      if let title = model.revealedTitle {
        Text(verbatim: title)
          .font(Typography.cardTitle)
          .foregroundStyle(Palette.primaryText)
          .accessibilityIdentifier("draw.revealed")
      } else {
        DrawCopy.prompt
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
      }
      if showsNotSaved {
        DrawCopy.notSaved
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
          .accessibilityIdentifier("draw.notSaved")
      }
      Button(action: model.requestDraw) { DrawCopy.drawButton.text }
        .accessibilityIdentifier("draw.button")
    }
  }

  /// The deck could not be loaded. It scrolls, so the explanation never
  /// truncates at the largest text size (A11Y-2), and the warning colour is
  /// always beside words (A11Y-4).
  private func deckFailed(isRetrying: Bool) -> some View {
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
        Button(action: model.requestRetry) { (isRetrying ? DrawCopy.retryingButton : DrawCopy.retryButton).text }
          .disabled(isRetrying)
          .accessibilityHint(DrawCopy.retryHint.text)
          .accessibilityIdentifier("draw.retry")
      }
    }
  }
}
