/// What the Draw area shows for the model's state (FR-DRAW-1, FR-DRAW-4,
/// FR-DRAW-8).
///
/// `DrawView` takes it from here rather than from the model, so a test of
/// this mapping checks the screen without rendering it. The revealed card
/// and its placeholder still come straight from the model.
struct DrawScreen: Equatable {
  // MARK: Lifecycle

  /// What the Draw area shows for `model` as it stands.
  @MainActor
  init(model: DrawModel) {
    switch model.deckStatus {
    case .loading:
      self.content = .draw(deckName: nil, showsNotSaved: model.saveStatus == .notSaved)
    case let .ready(name):
      self.content = .draw(deckName: name, showsNotSaved: model.saveStatus == .notSaved)
    case .failed:
      self.content = .deckFailed(isRetrying: model.isRetrying)
    }
  }

  // MARK: Internal

  /// The two screens of the Draw area.
  enum Content: Equatable {
    /// The draw control, with the deck's name once it has loaded, and the
    /// not-saved notice when the card on show did not reach the journal.
    case draw(deckName: String?, showsNotSaved: Bool)

    /// The deck could not be loaded: a heading, an explanation and Retry, in
    /// place of the draw control. Retry is disabled while one is running.
    case deckFailed(isRetrying: Bool)
  }

  /// Which screen to show, and its details.
  let content: Content
}
