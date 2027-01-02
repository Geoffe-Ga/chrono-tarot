import DesignSystem

/// What the Draw area shows for the model's state (FR-DRAW-1, FR-DRAW-4,
/// FR-DRAW-5, FR-DRAW-8).
///
/// `DrawView` takes it from here rather than from the model, so a test of
/// this mapping checks the screen without rendering it.
struct DrawScreen: Equatable {
  // MARK: Lifecycle

  /// What the Draw area shows for `model` as it stands.
  @MainActor
  init(model: DrawModel) {
    // One mapping for the not-saved notice: the draw control shows it under
    // the button, and the reveal over the card (FR-DRAW-4).
    let showsNotSaved = model.saveStatus == .notSaved
    let screen: Content =
      switch model.deckStatus {
      case .failed:
        .deckFailed(DeckFailedScreen(isRetrying: model.isRetrying))
      case .loading:
        Self.drawOrReveal(model, deckName: nil, showsNotSaved: showsNotSaved)
      case let .ready(name):
        Self.drawOrReveal(model, deckName: name, showsNotSaved: showsNotSaved)
      }
    self.content = screen
    self.offersSettings = Self.offersSettings(on: screen, model: model)
    self.dailyControl = Self.dailyControl(on: screen, model: model)
    self.showsDailyUnreadable = model.showsDailyUnreadable
    let stagePhase = Self.stage(of: screen)
    self.stage = stagePhase
    self.look = model.shownLook
    // The gradient drifts only where someone can see it move. It holds
    // still behind the card, which covers the stage once it shows; in Always
    // On, where nothing moves (UX-6); behind a sheet; and while another page
    // is on screen (re: #134). Held still, it freezes where it is rather
    // than snapping to rest (DeckGradient, re: #152). While the app is not
    // active, wrist down or in the background, DeckGradient freezes it
    // itself, from the scene's phase (re: #160).
    self.isGradientDrifting = stagePhase != .card
      && !model.isAlwaysOn
      && model.destination == nil
      && model.isOnScreen
    // The orb draws the eye only at rest, where the gradient drifts behind
    // it: not while the draw it was pressed for runs, nor before the deck is
    // read, whose colours it is drawn in (#281).
    self.isOrbAttracting = isGradientDrifting && stagePhase == .orb && !model.isDrawing && look != nil
    self.doubleTap = Self.doubleTap(on: screen, model: model)
  }

  // MARK: Internal

  /// The screens of the Draw area.
  enum Content: Equatable {
    /// The draw control, with the deck's name once it has loaded, and the
    /// not-saved notice when the card on show did not reach the journal.
    case draw(deckName: String?, showsNotSaved: Bool)

    /// The drawn card at full height, turning over or revealed, with the
    /// not-saved notice over it when it did not reach the journal.
    case reveal(RevealScreen, showsNotSaved: Bool)

    /// The deck could not be loaded: a heading, an explanation and Retry, in
    /// place of the draw control. Retry is disabled while one is running.
    case deckFailed(DeckFailedScreen)
  }

  /// What Double Tap, the watch's primary-action gesture, does (UX-3).
  enum DoubleTap: Equatable {
    /// Draws a card: at the draw control, or again on a revealed card.
    case draw

    /// Retries the deck that failed to load.
    case retry
  }

  /// Which screen to show, and its details.
  let content: Content

  /// Whether the gear that opens Settings shows: at the draw control and on
  /// the deck-failure screen, so Settings is reachable while the deck has
  /// failed; not while a draw runs, whose reveal would shut the sheet; and
  /// not over the card, which is shown at full height.
  let offersSettings: Bool

  /// The card of the day's control beside the gear: at the draw control
  /// alone, and not while a draw runs. There is none over the card, nor on
  /// the deck-failure screen, where no card can be drawn.
  let dailyControl: DailyControl?

  /// Whether the words above the orb say that the journal could not be read
  /// for the card of the day.
  let showsDailyUnreadable: Bool

  /// What the draw stage shows: the orb at the draw control, the card's
  /// outline while the orb morphs into it, then the card; `nil` on the
  /// deck-failure screen, which replaces the stage.
  let stage: DrawStagePhase?

  /// The deck's look (DS-6), or `nil` before the deck has loaded.
  let look: DeckLook?

  /// Whether the gradient drifts: behind the orb and the outline, not behind
  /// the card, a sheet or another page, and not in Always On.
  let isGradientDrifting: Bool

  /// Whether the orb draws the eye with its glimmer and its sparks.
  let isOrbAttracting: Bool

  /// What Double Tap does on this screen, or `nil` for nothing: while a draw
  /// runs, while the card is on its way, while a Retry runs, and while a
  /// sheet is up, which has controls of its own.
  let doubleTap: DoubleTap?

  /// The orb's tint, or `nil` for the neutral token before the deck has
  /// loaded.
  var orbTint: DeckTint? {
    look?.tint
  }

  /// The shade of the orb's glyph that reads at 4.5:1 on its tint (A11Y-3):
  /// light on the neutral token.
  var orbForeground: OrbForeground {
    look?.onTint ?? .light
  }

  /// The stops of the gradient behind the orb; none before the deck has
  /// loaded.
  var gradient: [DeckTint] {
    look?.backdrop ?? []
  }

  // MARK: Private

  /// The stage for `content`.
  private static func stage(of content: Content) -> DrawStagePhase? {
    switch content {
    case .draw: .orb
    case let .reveal(reveal, _): reveal.showsOutline ? .outline : .card
    case .deckFailed: nil
    }
  }

  /// What Double Tap does on `content` (assumed defaults on #30): Draw's
  /// primary action at the draw control and on a revealed card, which
  /// draws again, and Retry on the deck-failure screen.
  @MainActor
  private static func doubleTap(on content: Content, model: DrawModel) -> DoubleTap? {
    guard model.destination == nil else {
      return nil
    }

    switch content {
    case let .deckFailed(failed):
      return failed.isRetrying ? nil : .retry
    case .draw:
      return model.isDrawing ? nil : .draw
    case let .reveal(reveal, _):
      return reveal.isSettled && !model.isDrawing ? .draw : nil
    }
  }

  /// The card of the day's control on `content`, and none while a draw runs.
  @MainActor
  private static func dailyControl(on content: Content, model: DrawModel) -> DailyControl? {
    guard case .draw = content, !model.isDrawing else {
      return nil
    }

    return DailyControl(status: model.dailyStatus)
  }

  /// Whether `content` offers the gear: not over the card at full height, and
  /// elsewhere unless a draw runs.
  @MainActor
  private static func offersSettings(on content: Content, model: DrawModel) -> Bool {
    if case .reveal = content {
      return false
    }
    return model.canOpenSettings
  }

  /// The drawn card while it is on screen, and the draw control otherwise.
  @MainActor
  private static func drawOrReveal(_ model: DrawModel, deckName: String?, showsNotSaved: Bool) -> Content {
    if let reveal = RevealScreen(model: model) {
      return .reveal(reveal, showsNotSaved: showsNotSaved)
    }
    return .draw(deckName: deckName, showsNotSaved: showsNotSaved)
  }
}
