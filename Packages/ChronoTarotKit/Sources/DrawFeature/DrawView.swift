import DesignSystem
public import SwiftUI

/// The Draw area: the draw control with the deck's name and the gear that
/// opens Settings, then the drawn card turning over at full height with its
/// detail in a sheet, or, when the deck cannot be loaded, a screen that says
/// so with a Retry.
///
/// The draw control is still a plain button; the glass orb arrives with #28.
/// Every word comes from DrawFeature's String Catalog through `DrawCopy`
/// (NFR-7, docs/adr/0019). The Settings screen belongs to another feature,
/// so AppShell hands it in as `settings` (ARCH-1).
public struct DrawView<SettingsContent: View>: View {
  // MARK: Lifecycle

  /// Creates the view over its model, presenting `settings` when the gear
  /// is tapped.
  public init(model: DrawModel, @ViewBuilder settings: @escaping () -> SettingsContent) {
    self.model = model
    self.settings = settings
  }

  // MARK: Public

  public var body: some View {
    // The tasks and the sheet hang on this stack, never on the switch inside
    // it. SwiftUI gives a modifier on a conditional view to each branch, so
    // swapping screens, the draw control for the card or for the failure
    // screen, would count as a new appearance and start the tasks again.
    // The gear gets a row of its own above the screen, so it never covers
    // the deck's name or the failure heading, and the row goes with the
    // gear while the card is shown at full height.
    VStack(spacing: .zero) {
      if DrawScreen(model: model).showsSettingsButton {
        HStack { Spacer(); settingsButton }
      }
      ZStack { content(DrawScreen(model: model).content) }
    }
    .padding(Spacing.small)
    // The draw runs in the view's task, so it is structured (ARCH-8). The
    // task restarts when a request arrives, and returns at once when there
    // is none.
    .task(id: model.isDrawing) { await model.completeRequestedDraw() }
    // The deck loads when the area appears, so its name, or its failure,
    // shows before the first tap, and again after each Retry, which
    // changes the attempt (FR-DRAW-1, FR-DRAW-8).
    .task(id: model.deckLoadAttempt) { await model.loadDeck() }
    // The reveal is waited out in the view's task too, keyed on the phase,
    // so a skip or leaving Draw cancels the wait (UX-1, ARCH-8).
    .task(id: model.phase) { await model.finishReveal() }
    // Once the wearer has put a card away, it is written down, so the
    // swipe hint stays retired at the next launch.
    .task(id: model.isSwipeHintRetired) { await model.rememberSwipeHint() }
    .sheet(item: $model.destination, content: detailSheet)
  }

  // MARK: Internal

  /// The sheet for `destination`.
  @ViewBuilder
  func detailSheet(for destination: DrawDestination) -> some View {
    switch destination {
    case let .cardDetail(detail):
      CardDetailView(detail: detail, done: model.dismissDetail)
    case .settings:
      settings()
    }
  }

  // MARK: Private

  @Bindable private var model: DrawModel

  /// The Settings screen, from DecksFeature through AppShell.
  private let settings: () -> SettingsContent

  /// The gear that opens Settings (SPEC 6.1): an icon with a hit target of
  /// the full minimum size. It sits in a row of the stack rather than in a
  /// toolbar, as card detail's Done does, so it is one element to find and
  /// to focus.
  private var settingsButton: some View {
    Button(action: model.showSettings) {
      Image(systemName: "gearshape.fill")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.secondaryText)
        .frame(minWidth: Spacing.tapTarget, minHeight: Spacing.tapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(DrawCopy.settingsButton.text)
    .accessibilityIdentifier("draw.settings")
  }

  /// The line saying the card on show could not be saved (FR-DRAW-4).
  private var notSavedLine: some View {
    DrawCopy.notSaved
      .text
      .font(Typography.caption)
      .foregroundStyle(Palette.warning)
      .accessibilityIdentifier("draw.notSaved")
  }

  /// "Reversed", on the line where a card's name goes: under the name in
  /// card detail, and at the foot of the card here, where the reveal shows
  /// the art and no name (owner ruling on #29). Not colour alone (A11Y-4).
  private var reversedLabel: some View {
    DrawCopy.reversed
      .text
      .font(Typography.caption)
      .foregroundStyle(Palette.primaryText)
      .padding(Spacing.small)
      .background(Palette.scrim, in: Capsule())
      .padding(Spacing.small)
      // Read as part of the card's label, which already says reversed.
      .accessibilityHidden(true)
      .accessibilityIdentifier("draw.reversed")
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
    .accessibilityLabel(DrawCopy.infoButton.text)
    .accessibilityIdentifier("draw.info")
  }

  @ViewBuilder
  private func content(_ content: DrawScreen.Content) -> some View {
    switch content {
    case let .draw(deckName, showsNotSaved):
      draw(deckName: deckName, showsNotSaved: showsNotSaved)
    case let .reveal(reveal, showsNotSaved):
      revealedCard(reveal, showsNotSaved: showsNotSaved)
    case let .deckFailed(isRetrying):
      deckFailed(isRetrying: isRetrying)
    }
  }

  /// The deck's name, the prompt, the not-saved line and the Draw button.
  private func draw(deckName: String?, showsNotSaved: Bool) -> some View {
    VStack(spacing: Spacing.medium) {
      if let deckName {
        Text(verbatim: deckName)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("draw.deckName")
      }
      DrawCopy.prompt
        .text
        .font(Typography.body)
        .foregroundStyle(Palette.secondaryText)
      if showsNotSaved {
        notSavedLine
      }
      Button(action: model.requestDraw) { DrawCopy.drawButton.text }
        .accessibilityIdentifier("draw.button")
    }
  }

  /// The drawn card at full height. A tap skips the turn or opens detail; a
  /// vertical swipe returns to the draw control.
  private func revealedCard(_ reveal: RevealScreen, showsNotSaved: Bool) -> some View {
    Button(action: model.tapCard) {
      RevealingCard(
        imageURL: reveal.card.imageURL,
        aspectRatio: reveal.card.aspectRatio,
        isReversed: reveal.isReversed,
        isSettled: reveal.isSettled,
      )
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: reveal.card.accessibilityLabel))
    .accessibilityHint(reveal.cardHint.text)
    .accessibilityIdentifier("draw.card")
    .accessibilityAction(named: DrawCopy.backToDraw.text, model.returnToDrawControl)
    .simultaneousGesture(DragGesture(minimumDistance: Spacing.large).onEnded(swiped))
    .overlay(alignment: .top) { cardNotices(reveal, showsNotSaved: showsNotSaved) }
    .overlay(alignment: .bottomLeading) {
      if reveal.showsReversedLabel {
        reversedLabel
      }
    }
    .overlay(alignment: .bottomTrailing) {
      if reveal.showsInfoButton {
        infoButton
      }
    }
    .id(reveal.card)
  }

  /// What is said over the top of the card: that it was not saved, and how
  /// to draw again.
  private func cardNotices(_ reveal: RevealScreen, showsNotSaved: Bool) -> some View {
    VStack(spacing: Spacing.small) {
      if showsNotSaved {
        notSavedLine
          .padding(Spacing.small)
          .background(Palette.scrim, in: Capsule())
      }
      if reveal.showsSwipeHint {
        DrawCopy.swipeHint
          .text
          .font(Typography.caption)
          .foregroundStyle(Palette.primaryText)
          .padding(Spacing.small)
          .background(Palette.scrim, in: Capsule())
          .accessibilityIdentifier("draw.swipeHint")
      }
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

  /// Hands a finished swipe on the card to the model.
  private func swiped(_ value: DragGesture.Value) {
    model.swipeCard(width: value.translation.width, height: value.translation.height)
  }
}
