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
    switch model.deckStatus {
    case .failed:
      self.content = .deckFailed(isRetrying: model.isRetrying)
    case .loading:
      self.content = Self.drawOrReveal(model, deckName: nil, showsNotSaved: showsNotSaved)
    case let .ready(name):
      self.content = Self.drawOrReveal(model, deckName: name, showsNotSaved: showsNotSaved)
    }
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
    case deckFailed(isRetrying: Bool)
  }

  /// Which screen to show, and its details.
  let content: Content

  /// Whether the gear that opens Settings is offered: at the draw control
  /// and on the deck-failure screen, so Settings is reachable while the deck
  /// has failed, but not over the card, which is shown at full height.
  var showsSettingsButton: Bool {
    if case .reveal = content {
      return false
    }
    return true
  }

  // MARK: Private

  /// The drawn card while it is on screen, and the draw control otherwise.
  @MainActor
  private static func drawOrReveal(_ model: DrawModel, deckName: String?, showsNotSaved: Bool) -> Content {
    if let reveal = RevealScreen(model: model) {
      return .reveal(reveal, showsNotSaved: showsNotSaved)
    }
    return .draw(deckName: deckName, showsNotSaved: showsNotSaved)
  }
}
