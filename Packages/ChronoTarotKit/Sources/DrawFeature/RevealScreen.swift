/// The drawn card at full height, as the Draw area shows it while it turns
/// over and once it is revealed (UX-1, FR-DRAW-5).
///
/// `DrawScreen` makes one when the reveal is on screen, so `DrawView` takes
/// these from here rather than deciding them itself, and a test of this
/// mapping checks the reveal's parts of the screen without rendering it
/// (ARCH-12). Whether the card was saved is `DrawScreen`'s, one mapping for
/// both screens.
struct RevealScreen: Equatable {
  // MARK: Lifecycle

  /// The reveal for `model` as it stands, or `nil` when the draw control is
  /// on screen instead: before the first draw, or after a swipe put the card
  /// away.
  @MainActor
  init?(model: DrawModel) {
    guard model.phase != .idle, let drawn = model.revealedCard else {
      return nil
    }

    let settled = model.phase == .revealed
    self.card = drawn
    self.isSettled = settled
    self.showsInfoButton = settled
    self.showsSwipeHint = settled && !model.hasSwipedBack
    self.cardHint = settled ? .cardHintDetail : .cardHintSkip
  }

  // MARK: Internal

  /// The card at full height.
  let card: CardDetail

  /// Whether the card has finished turning over.
  let isSettled: Bool

  /// Whether the info button that opens card detail is offered: only once
  /// the card is face up.
  let showsInfoButton: Bool

  /// Whether the hint that a swipe up draws again shows: on revealed cards,
  /// until the wearer has swiped one away (owner ruling, 2026-12-06).
  let showsSwipeHint: Bool

  /// What a tap on the card does, for VoiceOver: while the card turns over a
  /// tap shows it at once; once revealed it opens card detail.
  let cardHint: DrawCopy
}
