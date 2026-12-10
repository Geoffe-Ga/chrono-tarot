import DesignSystem
import DrawService
import TarotCore

/// The reveal and card detail (UX-1, FR-DRAW-4, FR-DRAW-5, FR-DRAW-6).
///
/// A draw that the service has saved, or failed to save, starts the reveal:
/// the card turns over for ``Motion/reveal`` on the injected clock, and a tap
/// skips to the end. The revealed card opens its detail when tapped or from
/// the info button; Done returns to it, and a swipe returns to the draw
/// control.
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

  /// A swipe on the card that ended `width` and `height` points from where
  /// it began. A mostly vertical swipe returns to the draw control; a
  /// sideways one belongs to the paged areas.
  func swipeCard(width: Double, height: Double) {
    if abs(height) > abs(width) {
      hasSwipedBack = true
      returnToDrawControl()
    }
  }

  /// Puts the card away and shows the draw control again. The card stays in
  /// the journal; only the screen changes.
  func returnToDrawControl() {
    destination = nil
    phase = .idle
  }
}

extension DrawModel {
  /// Starts turning over the card `draw` turned up. It is called only after
  /// the service returned, so the card was saved, or failed to save, before
  /// its reveal begins (FR-DRAW-4). Draws are upright until #29.
  func beginReveal(of draw: CardDraw) {
    revealedCard = CardDetail(draw: draw, orientation: .upright)
    destination = nil
    phase = .revealing
  }

  /// Opens the revealed card's detail.
  private func openDetail() {
    destination = revealedCard.map(DrawDestination.cardDetail)
  }
}
