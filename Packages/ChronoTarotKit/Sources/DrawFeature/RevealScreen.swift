/// What the Draw area shows for the reveal, for the model's state (UX-1,
/// FR-DRAW-4, FR-DRAW-5).
///
/// `DrawView` takes these from here rather than deciding them itself, so a
/// test of this mapping checks the reveal's parts of the screen without
/// rendering it (ARCH-12).
struct RevealScreen: Equatable {
  // MARK: Lifecycle

  /// What the Draw area shows for `model` as it stands.
  @MainActor
  init(model: DrawModel) {
    self.card = model.phase == .idle ? nil : model.revealedCard
    self.isSettled = model.phase == .revealed
    self.showsInfoButton = model.phase == .revealed
    self.showsNotSaved = card != nil && model.saveStatus == .notSaved
  }

  // MARK: Internal

  /// The card at full height, or `nil` when the draw control is on screen.
  let card: CardDetail?

  /// Whether the card has finished turning over.
  let isSettled: Bool

  /// Whether the info button that opens card detail is offered: only once
  /// the card is face up.
  let showsInfoButton: Bool

  /// Whether the line saying the card was not saved shows over the card
  /// (FR-DRAW-4). At the draw control, the draw control shows it.
  let showsNotSaved: Bool
}
