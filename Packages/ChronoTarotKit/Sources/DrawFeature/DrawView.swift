import DesignSystem
public import SwiftUI
import TarotCore

/// The Draw area: the deck's name, the card on show, and the draw control.
///
/// A placeholder layout for the tracer. The reveal, the glass orb and the card
/// art arrive in Epic 3.
public struct DrawView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: DrawModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    VStack(spacing: Spacing.medium) {
      deckLine
      if let title = model.revealedTitle {
        Text(verbatim: title)
          .font(Typography.cardTitle)
          .foregroundStyle(Palette.primaryText)
          .accessibilityIdentifier("draw.revealed")
      } else {
        Text("Tap Draw for a card")
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
      }
      if model.saveStatus == .notSaved {
        Text("Not saved to the journal")
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
          .accessibilityIdentifier("draw.notSaved")
      }
      Button("Draw", action: model.requestDraw)
        .accessibilityIdentifier("draw.button")
    }
    .padding(Spacing.small)
    // The draw runs in the view's task, so it is structured (ARCH-8). The task
    // restarts when a request arrives, and returns at once when there is none.
    .task(id: model.isDrawing) { await model.completeRequestedDraw() }
    // The deck loads when the area appears, so its name, or its failure,
    // shows before the first tap (FR-DRAW-1, FR-DRAW-8).
    .task { await model.loadDeck() }
  }

  // MARK: Private

  private let model: DrawModel

  /// The deck's name once it has loaded, or one line saying it could not be
  /// loaded. #31 replaces that line with the explanatory screen and a retry.
  @ViewBuilder
  private var deckLine: some View {
    switch model.deckStatus {
    case .loading:
      EmptyView()

    case let .ready(name):
      Text(verbatim: name)
        .font(Typography.caption)
        .foregroundStyle(Palette.secondaryText)
        .accessibilityIdentifier("draw.deckName")

    case .failed:
      Text("This deck could not be loaded")
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .accessibilityIdentifier("draw.deckFailed")
    }
  }
}
