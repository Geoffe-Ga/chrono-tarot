import TarotCore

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
    self.showsOutline = model.phase == .morphing
    self.cardIdentifier = model.phase == .morphing ? "draw.outline" : "draw.card"
    self.isSettled = settled
    self.showsInfoButton = settled
    self.showsScrollHint = model.showsScrollHint
    self.nudges = model.hint.nudges
    self.isReversed = drawn.orientation == .reversed
    self.showsReversedLabel = settled && drawn.orientation == .reversed
    self.stamp = settled ? drawn.stamp : nil
    self.cardHint = settled ? .cardHintDetail : .cardHintSkip
  }

  // MARK: Internal

  /// The card at full height.
  let card: CardDetail

  /// Whether the orb is still becoming the card's outline, so the outline is
  /// shown in the card's place and the card has not begun to turn.
  let showsOutline: Bool

  /// How UI tests find the card: `draw.outline` while the orb morphs into
  /// it, and `draw.card` once the card itself shows, so a test can tap the
  /// card while it turns over rather than the outline.
  let cardIdentifier: String

  /// Whether the card has finished turning over.
  let isSettled: Bool

  /// Whether the info button that opens card detail is offered: only once
  /// the card is face up.
  let showsInfoButton: Bool

  /// Whether the hint that scrolling puts the card away shows: over a card
  /// that a wearer who seems stuck has left lying, until they first put one
  /// away, at this launch or an earlier one (owner rulings, 2026-12-06,
  /// 2026-12-09 and 2027-01-02).
  let showsScrollHint: Bool

  /// How many times the card has been asked to bounce under the hint. Each
  /// rise is one bounce.
  let nudges: Int

  /// Whether the card was drawn reversed, so its face turns upside down once
  /// it shows (owner ruling on #29, 2026-12-09).
  let isReversed: Bool

  /// Whether the "Reversed" label shows over the card: once a reversed card
  /// is face up, so reversed is said in words and never by turning alone
  /// (A11Y-4).
  let showsReversedLabel: Bool

  /// The moon phase stamped over a card of the day once it is face up, or
  /// `nil` for none, as on every ordinary draw (FR-DAY-4).
  let stamp: MoonPhase?

  /// What a tap on the card does, for VoiceOver: while the card turns over a
  /// tap shows it at once; once revealed it opens card detail.
  let cardHint: DrawCopy
}
