import DesignSystem
public import SwiftUI

/// The Draw area: the draw control with the deck's name, then the drawn card
/// turning over at full height, and its detail in a sheet.
///
/// The draw control is still a plain button; the glass orb arrives with #28.
public struct DrawView: View {
  // MARK: Lifecycle

  /// Creates the view over its model.
  public init(model: DrawModel) {
    self.model = model
  }

  // MARK: Public

  public var body: some View {
    let reveal = RevealScreen(model: model)
    Group {
      if let card = reveal.card {
        revealedCard(card, reveal: reveal)
      } else {
        drawControl(DrawScreen(model: model))
      }
    }
    // The draw runs in the view's task, so it is structured (ARCH-8). The task
    // restarts when a request arrives, and returns at once when there is none.
    .task(id: model.isDrawing) { await model.completeRequestedDraw() }
    // The deck loads when the area appears, so its name, or its failure,
    // shows before the first tap (FR-DRAW-1, FR-DRAW-8).
    .task { await model.loadDeck() }
    // The reveal is waited out in the view's task too, keyed on the phase, so
    // a skip or leaving Draw cancels the wait (UX-1, ARCH-8).
    .task(id: model.phase) { await model.finishReveal() }
    .sheet(item: $model.destination, content: detailSheet)
  }

  // MARK: Internal

  /// The sheet for `destination`.
  @ViewBuilder
  func detailSheet(for destination: DrawDestination) -> some View {
    switch destination {
    case let .cardDetail(detail):
      CardDetailView(detail: detail, done: model.dismissDetail)
    }
  }

  // MARK: Private

  @Bindable private var model: DrawModel

  /// The line saying the card on show could not be saved (FR-DRAW-4).
  private var notSavedLine: some View {
    Text("Not saved to the journal")
      .font(Typography.caption)
      .foregroundStyle(Palette.warning)
      .accessibilityIdentifier("draw.notSaved")
  }

  /// The info button, which opens card detail: a small icon with a hit
  /// target of the full minimum size.
  private var infoButton: some View {
    Button(action: model.showInfo) {
      Image(systemName: "info.circle.fill")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.primaryText, Palette.scrim)
        .frame(minWidth: Spacing.tapTarget, minHeight: Spacing.tapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("Card detail"))
    .accessibilityIdentifier("draw.info")
  }

  /// The deck line, the prompt, the not-saved line and the Draw button.
  private func drawControl(_ screen: DrawScreen) -> some View {
    VStack(spacing: Spacing.medium) {
      deckLine(screen.deckLine)
      Text("Tap Draw for a card")
        .font(Typography.body)
        .foregroundStyle(Palette.secondaryText)
      if model.saveStatus == .notSaved {
        notSavedLine
      }
      Button("Draw", action: model.requestDraw)
        .disabled(!screen.isDrawEnabled)
        .accessibilityIdentifier("draw.button")
    }
    .padding(Spacing.small)
  }

  /// The drawn card at full height. A tap skips the turn or opens detail; a
  /// vertical swipe returns to the draw control.
  private func revealedCard(_ card: CardDetail, reveal: RevealScreen) -> some View {
    Button(action: model.tapCard) {
      RevealingCard(imageURL: card.imageURL, aspectRatio: card.aspectRatio, isSettled: reveal.isSettled)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text("\(card.name), \(Text(card.orientationLabel)), \(card.deckName)"))
    .accessibilityHint(Text(reveal.cardHint))
    .accessibilityIdentifier("draw.card")
    .accessibilityAction(named: Text("Back to Draw"), model.returnToDrawControl)
    .simultaneousGesture(DragGesture(minimumDistance: Spacing.large).onEnded(swiped))
    .overlay(alignment: .top) {
      VStack(spacing: Spacing.small) {
        if reveal.showsNotSaved {
          notSavedLine
            .padding(Spacing.small)
            .background(Palette.scrim, in: Capsule())
        }
        if reveal.showsSwipeHint {
          Text("Swipe up to draw again")
            .font(Typography.caption)
            .foregroundStyle(Palette.primaryText)
            .padding(Spacing.small)
            .background(Palette.scrim, in: Capsule())
            .accessibilityIdentifier("draw.swipeHint")
        }
      }
    }
    .overlay(alignment: .bottomTrailing) {
      if reveal.showsInfoButton {
        infoButton
      }
    }
    .id(card)
  }

  /// The deck's name once it has loaded, or one line saying it could not be
  /// loaded. #31 replaces that line with the explanatory screen and a retry.
  @ViewBuilder
  private func deckLine(_ line: DrawScreen.DeckLine?) -> some View {
    if let line {
      switch line {
      case let .name(name):
        Text(verbatim: name)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier(line.accessibilityIdentifier)

      case .failed:
        Text("This deck could not be loaded")
          .font(Typography.caption)
          .foregroundStyle(Palette.warning)
          .accessibilityIdentifier(line.accessibilityIdentifier)
      }
    }
  }

  /// Hands a finished swipe on the card to the model.
  private func swiped(_ value: DragGesture.Value) {
    model.swipeCard(width: value.translation.width, height: value.translation.height)
  }
}
