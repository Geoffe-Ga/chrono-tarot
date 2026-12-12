import DesignSystem
import DrawService

/// The reveal and card detail (UX-1, FR-DRAW-4, FR-DRAW-5, FR-DRAW-6).
///
/// A draw that the service has saved, or failed to save, starts the reveal:
/// the card turns over for ``Motion/reveal`` on the injected clock, and a tap
/// skips to the end. With quick reveal on, the card shows face up at once.
/// The revealed card opens its detail when tapped or from the info button;
/// Done returns to it, and a swipe returns to the draw control.
public extension DrawModel {
  /// Waits out the reveal on the clock, then shows the card face up. The
  /// view runs it in a task keyed on `phase`, so leaving Draw cancels the
  /// wait (ARCH-8) and the card is still turning over when Draw returns.
  /// Outside the reveal it returns at once.
  func finishReveal() async {
    guard phase == .revealing else {
      return
    }

    do {
      try await clock.sleep(for: Motion.reveal)
    } catch {
      return
    }
    if phase == .revealing {
      phase = .revealed
    }
  }

  /// A tap on the card: while it turns over, the tap skips to the revealed
  /// card and opens nothing (UX-1); once revealed, it opens card detail.
  func tapCard() {
    switch phase {
    case .idle:
      return

    case .revealing:
      phase = .revealed

    case .revealed:
      openDetail()
    }
  }

  /// The info button, which is offered only once the card is revealed.
  func showInfo() {
    guard phase == .revealed else {
      return
    }

    openDetail()
  }

  /// Done in card detail: back to the revealed card.
  func dismissDetail() {
    destination = nil
  }

  /// Whether Settings can open now: not while a draw runs, because the
  /// reveal that ends it clears whatever is presented.
  var canOpenSettings: Bool {
    !isDrawing
  }

  /// The gear: opens Settings over Draw. It is offered at the draw control
  /// and while the deck has failed, never over the card, and is ignored
  /// while a draw runs.
  func showSettings() {
    guard canOpenSettings else {
      return
    }

    destination = .settings
  }

  /// A swipe on the card that ended `width` and `height` points from where
  /// it began. A mostly vertical swipe returns to the draw control; a
  /// sideways one belongs to the paged areas.
  func swipeCard(width: Double, height: Double) {
    if abs(height) > abs(width) {
      returnToDrawControl()
    }
  }

  /// Puts the card away and shows the draw control again, by a swipe or
  /// VoiceOver's Back to Draw. Either way the wearer has found how to draw
  /// again, so the hint that says how retires (re: #121). The card stays in
  /// the journal; only the screen changes.
  func returnToDrawControl() {
    isSwipeHintRetired = true
    destination = nil
    phase = .idle
  }
}

extension DrawModel {
  /// Starts turning over the card `draw` turned up, or, `quickly`, shows it
  /// face up at once with no turn to wait out (UX-1). It is called only
  /// after the service returned, so the card was saved, or failed to save,
  /// before its reveal begins (FR-DRAW-4).
  func beginReveal(of draw: CardDraw, quickly: Bool) {
    revealedCard = CardDetail(draw: draw)
    destination = nil
    phase = quickly ? .revealed : .revealing
  }

  /// Opens the revealed card's detail.
  private func openDetail() {
    destination = revealedCard.map(DrawDestination.cardDetail)
  }
}
