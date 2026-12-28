import DesignSystem
public import SwiftUI

// MARK: - DrawView

/// The Draw area: the glass orb with the deck's name over the deck's slow
/// gradient, the card of the day's control and the gear that opens Settings;
/// pressed, the orb morphs into the drawn card's outline, and the card turns
/// over at full height with its detail in a sheet. When the deck cannot be
/// loaded, a screen says so with a Retry.
///
/// The orb, its morph and the gradient are DesignSystem's `DrawStage` and
/// `DeckGradient`, which own the glass and the wearer's accessibility
/// settings; this view lays out what `DrawScreen` decides (ARCH-12).
/// Every word comes from DrawFeature's String Catalog through `DrawCopy`
/// (NFR-7, docs/adr/0019). The Settings screen and the note editor belong to
/// other features, so AppShell hands them in as `settings` and `noteEditor`
/// (ARCH-1, docs/adr/0026).
public struct DrawView<SettingsContent: View, NoteContent: View>: View {
  // MARK: Lifecycle

  /// Creates the view over its model, presenting `settings` when the gear
  /// is tapped, and `noteEditor` over card detail for the note it names,
  /// which calls back with the note it saved.
  public init(
    model: DrawModel,
    @ViewBuilder settings: @escaping () -> SettingsContent,
    @ViewBuilder noteEditor: @escaping (NoteTarget, @escaping @MainActor (String?) -> Void) -> NoteContent,
  ) {
    self.model = model
    self.settings = settings
    self.noteEditor = noteEditor
  }

  // MARK: Public

  public var body: some View {
    // The tasks and the sheet hang on this stack, never on the switch inside
    // it. SwiftUI gives a modifier on a conditional view to each branch, so
    // swapping screens, the draw control for the card or for the failure
    // screen, would count as a new appearance and start the tasks again.
    // The gear gets a row of its own above the screen, so it never covers
    // the deck's name or the failure heading. The row stays while a draw
    // runs, so the orb does not move before it morphs, and goes with the
    // gear while the card is shown at full height.
    let screen = DrawScreen(model: model)
    VStack(spacing: .zero) {
      if screen.settingsGear.holdsRow {
        HStack(spacing: Spacing.small) {
          if let daily = screen.dailyControl {
            DailyCardButton(control: daily, action: model.requestCardOfTheDay)
              // Offered all the width the gear leaves, before the spacer,
              // which would otherwise take a share of it from the words.
              .layoutPriority(1)
          }
          Spacer(minLength: .zero)
          settingsButton(isOffered: screen.settingsGear.isOffered)
        }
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
    // The deck's look, inside the sheet's presenter and not on it, so the
    // sheet's close button stays the system's (docs/adr/0040).
    .deckLook(screen.look)
    .sheet(item: $model.destination, content: detailSheet)
    .tint(nil)
    // The haptics are DesignSystem tokens, played as the model's counters
    // rise: once as a draw begins, once as its card lands face up (UX-5).
    .sensoryFeedback(Haptics.draw, trigger: model.drawFeedback)
    .sensoryFeedback(Haptics.reveal, trigger: model.revealFeedback)
    .sensoryFeedback(Haptics.saved, trigger: model.savedNotes)
    // A card the journal could not save plays the system's failure as its
    // not-saved line appears (UX-5, FR-DRAW-4).
    .sensoryFeedback(Haptics.failed, trigger: model.unsavedDraws)
    // So does a tap on the card of the day that the journal cannot answer.
    .sensoryFeedback(Haptics.failed, trigger: model.dailyFailures)
    // Always On is read here and decided in the model, which completes a
    // reveal under way and stills the gradient (UX-6, ARCH-12).
    .onChange(of: isLuminanceReduced, initial: true) { model.noteAlwaysOn(isLuminanceReduced) }
  }

  // MARK: Internal

  /// The sheet for `destination`.
  @ViewBuilder
  func detailSheet(for destination: DrawDestination) -> some View {
    switch destination {
    case let .cardDetail(detail):
      CardDetailView(detail: detail, note: model.revealedNote, editNote: editNoteAction, done: model.dismissDetail)
        .deckLook(model.shownLook)
        .sheetGround(model.shownLook)
        // Over detail, so closing the editor returns to it (FR-DRAW-6).
        .sheet(item: $model.noteEditor) { editor in
          noteSheet(for: editor).deckLook(model.shownLook).sheetGround(model.shownLook)
        }

    case .settings:
      // Settings tints its own pages, inside its navigation stack, whose
      // close button would otherwise take the tint (docs/adr/0040).
      settings().environment(\.deckLook, model.shownLook).sheetGround(model.shownLook)
    }
  }

  // MARK: Private

  @Bindable private var model: DrawModel

  /// Whether the screen is dimmed in Always On.
  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  /// The wearer's text size, which decides how the card's foot lays out.
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  /// The Settings screen, from DecksFeature through AppShell.
  private let settings: () -> SettingsContent

  /// The note editor, from JournalFeature through AppShell.
  private let noteEditor: (NoteTarget, @escaping @MainActor (String?) -> Void) -> NoteContent

  /// Card detail's note action: opens the editor, or `nil` for a card that
  /// was not saved, which cannot take a note.
  private var editNoteAction: (() -> Void)? {
    guard model.canEditNote else {
      return nil
    }

    return model.editNote
  }

  /// The gear that opens Settings (SPEC 6.1): an icon with a hit target of
  /// the full minimum size. It sits in a row of the stack rather than in a
  /// toolbar, as card detail's Done does, so it is one element to find and
  /// to focus. Unless it `isOffered`, it only holds its row: unseen,
  /// disabled and hidden from VoiceOver.
  private func settingsButton(isOffered: Bool) -> some View {
    Button(action: model.showSettings) {
      Image(systemName: "gearshape.fill")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.onDeckSecondary)
        .frame(minWidth: Spacing.tapTarget, minHeight: Spacing.tapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .opacity(isOffered ? 1 : 0)
    .disabled(!isOffered)
    .accessibilityHidden(!isOffered)
    .accessibilityLabel(DrawCopy.settingsButton.text)
    .accessibilityIdentifier("draw.settings")
  }

  /// The draw control and the card share one branch, the stage, so the orb
  /// keeps its identity and can morph into the card's outline. The failure
  /// screen replaces the stage.
  @ViewBuilder
  private func content(_ screen: DrawScreen) -> some View {
    switch screen.content {
    case let .deckFailed(failed):
      DeckFailedView(screen: failed, answersDoubleTap: screen.doubleTap == .retry, retry: model.requestRetry)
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
          prompt: { prompt(screen, fit: $0) },
          card: card(screen.content, answersDoubleTap: screen.doubleTap == .draw),
        )
      }
    }
  }

  /// What sits above the orb at the draw control, laid out as `fit` says.
  @ViewBuilder
  private func prompt(_ screen: DrawScreen, fit: OrbStageFit) -> some View {
    if case let .draw(deckName, showsNotSaved) = screen.content {
      DrawWords(
        deckName: deckName,
        showsNotSaved: showsNotSaved,
        showsDailyUnreadable: screen.showsDailyUnreadable,
        fit: fit,
      )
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
    .overlay {
      CardOverlay(
        reveal: reveal,
        showsNotSaved: showsNotSaved,
        foot: CardFoot.arrangement(for: dynamicTypeSize),
        showInfo: model.showInfo,
      )
    }
    .id(reveal.card)
  }

  /// The note editor for `target`, which tells the model what it saved.
  private func noteSheet(for target: NoteTarget) -> NoteContent {
    noteEditor(target) { note in
      model.noteSaved(note, from: target)
    }
  }

  /// Hands a finished swipe on the card to the model.
  private func swiped(_ value: DragGesture.Value) {
    model.swipeCard(width: value.translation.width, height: value.translation.height)
  }
}

public extension DrawView where NoteContent == EmptyView {
  /// Creates the view with no note editor, so detail's note action opens
  /// nothing: for previews and tests of what Draw shows.
  init(model: DrawModel, @ViewBuilder settings: @escaping () -> SettingsContent) {
    self.init(model: model, settings: settings) { _, _ in EmptyView() }
  }
}
