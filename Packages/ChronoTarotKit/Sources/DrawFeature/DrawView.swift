import DesignSystem
public import SwiftUI

/// The Draw area: the glass orb with the deck's name over the deck's slow
/// gradient, and the gear that opens Settings; pressed, the orb morphs into
/// the drawn card's outline, and the card turns over at full height with its
/// detail in a sheet. When the deck cannot be loaded, a screen says so with a
/// Retry.
///
/// The orb, its morph and the gradient are DesignSystem's `DrawStage` and
/// `DeckGradient`, which own the glass and the wearer's accessibility
/// settings; this view lays out what `DrawScreen` decides (ARCH-12).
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
    let screen = DrawScreen(model: model)
    VStack(spacing: .zero) {
      if screen.showsSettingsButton {
        HStack { Spacer(); settingsButton }
      }
      ZStack { content(screen) }
    }
    .padding(Spacing.small)
    // The whole screen, not just the card's width, so the gradient behind
    // it reaches every edge.
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    // Behind everything, never hit and hidden from VoiceOver.
    .background { DeckGradient(stops: screen.gradient, isAnimating: screen.isGradientDrifting) }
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
    // The haptics are DesignSystem tokens, played as the model's counters
    // rise: once as a draw begins, once as its card lands face up (UX-5).
    .sensoryFeedback(Haptics.draw, trigger: model.drawFeedback)
    .sensoryFeedback(Haptics.reveal, trigger: model.revealFeedback)
    // Always On is read here and decided in the model, which completes a
    // reveal under way and rests the gradient (UX-6, ARCH-12).
    .onChange(of: isLuminanceReduced, initial: true) { model.noteAlwaysOn(isLuminanceReduced) }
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

  /// Whether the screen is dimmed in Always On.
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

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

  /// The draw control and the card share one branch, the stage, so the orb
  /// keeps its identity and can morph into the card's outline. The failure
  /// screen replaces the stage.
  @ViewBuilder
  private func content(_ screen: DrawScreen) -> some View {
    switch screen.content {
    case let .deckFailed(isRetrying):
      DeckFailedView(isRetrying: isRetrying, answersDoubleTap: screen.doubleTap == .retry, retry: model.requestRetry)
    case .draw,
         .reveal:
      if let phase = screen.stage {
        DrawStage(
          phase: phase,
          tint: screen.orbTint,
          foreground: screen.orbForeground,
          orb: OrbAction(
            label: DrawCopy.drawButton.text,
            identifier: "draw.button",
            answersDoubleTap: screen.doubleTap == .draw,
            action: model.requestDraw,
          ),
          prompt: prompt(screen.content),
          card: card(screen.content, answersDoubleTap: screen.doubleTap == .draw),
        )
      }
    }
  }

  /// What sits above the orb at the draw control.
  @ViewBuilder
  private func prompt(_ content: DrawScreen.Content) -> some View {
    if case let .draw(deckName, showsNotSaved) = content {
      draw(deckName: deckName, showsNotSaved: showsNotSaved)
    }
  }

  /// The drawn card, or the space it will fill while the orb morphs.
  @ViewBuilder
  private func card(_ content: DrawScreen.Content, answersDoubleTap: Bool) -> some View {
    if case let .reveal(reveal, showsNotSaved) = content {
      revealedCard(reveal, showsNotSaved: showsNotSaved)
        .background { drawAgain(answersDoubleTap: answersDoubleTap) }
    }
  }

  /// Double Tap's draw-again on a revealed card, which has no draw control
  /// on screen: a control under the card that no touch reaches and VoiceOver
  /// skips, which offers Back to Draw instead, so it answers Double Tap alone
  /// (assumed default on #30).
  private func drawAgain(answersDoubleTap: Bool) -> some View {
    Button(action: model.requestDraw) { Color.clear }
      .buttonStyle(.plain)
      .handGestureShortcut(.primaryAction, isEnabled: answersDoubleTap)
      .accessibilityHidden(true)
  }

  /// The deck's name, the prompt and the not-saved line, above the orb.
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
    }
    .multilineTextAlignment(.center)
    // The orb below takes what height is left, so the words take theirs
    // first and wrap rather than truncate (A11Y-2).
    .fixedSize(horizontal: false, vertical: true)
  }

  /// The drawn card at full height: while the orb morphs, the space it will
  /// fill, around which the stage draws the outline; then the card turning
  /// over. A tap skips the morph and the turn, or opens detail; a vertical
  /// swipe returns to the draw control.
  private func revealedCard(_ reveal: RevealScreen, showsNotSaved: Bool) -> some View {
    Button(action: model.tapCard) {
      if reveal.showsOutline {
        CardSpace(aspectRatio: reveal.card.aspectRatio)
      } else {
        RevealingCard(
          imageURL: reveal.card.imageURL,
          aspectRatio: reveal.card.aspectRatio,
          isReversed: reveal.isReversed,
          isSettled: reveal.isSettled,
        )
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: reveal.card.accessibilityLabel))
    .accessibilityHint(reveal.cardHint.text)
    .accessibilityIdentifier(reveal.cardIdentifier)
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

  /// Hands a finished swipe on the card to the model.
  private func swiped(_ value: DragGesture.Value) {
    model.swipeCard(width: value.translation.width, height: value.translation.height)
  }
}
