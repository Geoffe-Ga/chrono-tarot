import DesignSystem
public import SwiftUI
import TarotCore

/// The Draw area: the card on show and the draw control.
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
      if let card = model.revealed {
        Text(verbatim: card.title)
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
  }

  // MARK: Private

  private let model: DrawModel
}
