public import TarotCore

/// The Digital Crown in a group's list: it steps card to card, with a
/// detent for each step (UX-4, UX-5).
public extension ReferenceModel {
  /// The card in focus in the group's list on screen. The list binds its
  /// scroll position to it, so turning the Crown moves it card by card.
  var focusedCard: CardPosition? {
    focus.current
  }

  /// How many Crown detents have played. The list plays ``Haptics/step``
  /// each time it changes.
  var stepFeedback: Int {
    focus.steps
  }

  /// Moves focus to `position`, as the list's scroll position settles
  /// there. `isAlwaysOn` is whether the screen is dimmed in Always On at that
  /// moment, which the view reads from its environment as it moves: no
  /// detent plays then (UX-6). Focus only moves: it opens no card and
  /// records none as viewed.
  func moveFocus(to position: CardPosition?, isAlwaysOn: Bool) {
    focus.move(to: position, isAlwaysOn: isAlwaysOn)
  }
}
