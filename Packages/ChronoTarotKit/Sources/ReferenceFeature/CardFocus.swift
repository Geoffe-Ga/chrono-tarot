import TarotCore

/// The card a group's list has in focus as the Digital Crown turns it, and
/// how many detents the moves between cards have played (UX-4, UX-5).
///
/// A detent plays for each move from one card in focus to another. None
/// plays as a list settles on its first card, for the same card again, as
/// focus clears, or while the screen is dimmed in Always On, when the wrist
/// is down (UX-6, assumed default on #36). The decision is here, not in the
/// view, so it is tested without one (ARCH-12).
struct CardFocus: Equatable {
  /// The card in focus, or `nil` before the list has settled on one.
  private(set) var current: CardPosition?

  /// How many detents have played. The view plays one each time it changes.
  private(set) var steps = 0

  /// Moves focus to `position`, playing a detent if it moved from one card
  /// to another while the screen is lit.
  mutating func move(to position: CardPosition?, isAlwaysOn: Bool) {
    if !isAlwaysOn, let current, let position, position != current {
      steps += 1
    }
    current = position
  }

  /// Clears focus, as a new list opens with no card settled yet. The count
  /// of detents runs on, so the next change of it is always a new detent.
  mutating func clear() {
    current = nil
  }
}
