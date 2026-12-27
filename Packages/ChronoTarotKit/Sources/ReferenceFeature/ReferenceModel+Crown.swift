public import TarotCore

/// The Digital Crown in a group's list: it steps card to card, with a
/// detent for each step (UX-4, UX-5).
public extension ReferenceModel {
  /// The card in focus in the group's list on screen. The list binds its
  /// scroll position to it, so turning the Crown moves it card by card.
  /// Setting it is a move: it plays a detent unless the screen is dimmed in
  /// Always On (``noteAlwaysOn(_:)``). Focus only moves: it opens no card
  /// and records none as viewed.
  ///
  /// The list binds `$model.focusedCard`, a key-path binding of the same
  /// identity on every redraw, as Draw binds its own focus.
  var focusedCard: CardPosition? {
    get { focus.current }
    set { focus.move(to: newValue, isAlwaysOn: isAlwaysOn) }
  }

  /// How many Crown detents have played. The list plays ``Haptics/step``
  /// each time it changes.
  var stepFeedback: Int {
    focus.steps
  }

  /// The screen dimming in Always On, or lighting again, as the page reads
  /// it from its environment. No detent plays while it is dimmed (UX-6).
  func noteAlwaysOn(_ isOn: Bool) {
    isAlwaysOn = isOn
  }
}
