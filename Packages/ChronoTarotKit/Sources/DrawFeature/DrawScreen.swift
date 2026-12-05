/// The deck line and the state of the Draw button for the model's state
/// (FR-DRAW-1, FR-DRAW-8).
///
/// `DrawView` takes both from here rather than from the model, so a test of
/// this mapping checks those two parts of the screen without rendering it.
/// The revealed card and its info button come from `RevealScreen`; the
/// not-saved line under the draw control still comes straight from the model.
struct DrawScreen: Equatable {
  // MARK: Lifecycle

  /// What the Draw area shows for `model` as it stands.
  @MainActor
  init(model: DrawModel) {
    switch model.deckStatus {
    case .loading:
      self.deckLine = nil
    case let .ready(name):
      self.deckLine = .name(name)
    case .failed:
      self.deckLine = .failed
    }
    self.isDrawEnabled = model.canDraw
  }

  // MARK: Internal

  /// The line above the card about the deck.
  enum DeckLine: Equatable {
    /// The deck loaded, and has this name.
    case name(String)

    /// The deck could not be loaded. #31 replaces this line with the
    /// explanatory screen and its retry.
    case failed

    // MARK: Internal

    /// The identifier UI tests find the line by.
    var accessibilityIdentifier: String {
      switch self {
      case .name: "draw.deckName"
      case .failed: "draw.deckFailed"
      }
    }
  }

  /// The line about the deck, or `nil` while it loads.
  let deckLine: DeckLine?

  /// Whether Draw can be tapped. It cannot once the deck has failed to load:
  /// a tap would have nothing to draw from (FR-DRAW-8).
  let isDrawEnabled: Bool
}
