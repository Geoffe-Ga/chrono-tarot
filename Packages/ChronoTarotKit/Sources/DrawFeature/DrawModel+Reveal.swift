/// The reveal and card detail (UX-1, FR-DRAW-4, FR-DRAW-5, FR-DRAW-6).
///
/// A draw that the service has saved, or failed to save, starts the reveal:
/// the draw orb morphs into the card's outline for ``Motion/morph``, then the
/// card turns over for ``Motion/reveal``, each on the injected clock, and a
/// tap skips to the end of both. With quick reveal on, the card shows face up
/// at once, with no morph and no turn. The revealed card opens its detail
/// when tapped or from the info button; Done returns to it, and a swipe
/// returns to the draw control.
public extension DrawModel {
  /// Waits out the morph on the clock and then the turn on the turn clock,
  /// and shows the card face up. The view runs it in a task keyed on
  /// `phase`, so leaving Draw cancels the wait (ARCH-8) and the card is where
  /// it was when Draw returns; the morph's end changes the phase, which
  /// restarts the task for the turn. A tap that skips ends the wait. Outside
  /// the morph and the turn it returns at once.
  func finishReveal() async {
    while let wait = phase.wait {
      let waiting = phase
      do {
        try await waitClock(for: waiting).sleep(for: wait)
      } catch {
        return
      }
      guard phase == waiting else {
        return
      }

      if waiting == .morphing {
        phase = .revealing
      } else {
        land()
      }
    }
  }

  /// A tap on the card: while the orb morphs or the card turns over, the tap
  /// skips to the revealed card and opens nothing (UX-1); once revealed, it
  /// opens card detail.
  func tapCard() {
    switch phase {
    case .idle:
      return

    case .morphing,
         .revealing:
      land()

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

  /// The screen dimming into Always On, or brightening out of it, as the
  /// view reads it from the environment. A reveal under way when it dims
  /// completes at once, so the card lands face up rather than freezing mid
  /// turn; the card on show stays on show (UX-6, assumed default on #30). The
  /// scroll hint ends, and waits again once the screen is bright.
  func noteAlwaysOn(_ isOn: Bool) {
    isAlwaysOn = isOn
    hint.restart()
    if isOn, phase.isUnderway {
      land()
    }
  }

  /// The Draw area's page coming on screen, or another page replacing it,
  /// as AppShell reads it from the paged areas. The gradient freezes where it
  /// is while Draw is away (re: #152), and the scroll hint ends. A reveal under way
  /// is waited out by the view's task, which leaving the page already
  /// cancels (ARCH-8).
  func noteOnScreen(_ isOn: Bool) {
    isOnScreen = isOn
    hint.restart()
  }

  /// Shows the draw control, putting away the card on show and any sheet,
  /// for a wearer sent here by a widget rather than a swipe, so the hint that
  /// says how is still offered. A draw under way is left to finish.
  func showDrawControl() {
    guard !isDrawing, !phase.isUnderway else {
      return
    }

    destination = nil
    phase = .idle
  }

  /// Puts the card away and shows the draw control again, by a swipe or
  /// VoiceOver's Back to Draw. Either way the wearer has found how, so the
  /// hint that says how retires (re: #121). The card stays in the journal;
  /// only the screen changes.
  func returnToDrawControl() {
    isScrollHintRetired = true
    destination = nil
    phase = .idle
  }
}

extension DrawModel {
  /// Starts morphing the orb into the drawn card now on show, which then
  /// turns over, or, `quickly`, shows it face up at once with no morph and
  /// no turn to wait out (UX-1). It is called only after the service
  /// returned, so the card was saved, or failed to save, before its reveal
  /// begins (FR-DRAW-4).
  ///
  /// A draw from a revealed card, by Double Tap, has no orb on screen to
  /// morph from, so its card turns over at once in the last one's place
  /// (assumed default on #30, re: #133). A draw that comes back while the
  /// screen is dim in Always On shows its card face up at once, as quick
  /// reveal does (UX-6).
  ///
  /// Such a draw from a revealed card, under quick reveal or on a dim
  /// screen, can turn up the same card the same way up, and then nothing on
  /// screen changes. It still lands, and so plays the reveal haptic: that is
  /// the one sign the draw happened and was saved, and a change made only to
  /// be seen would move something where quick reveal and Always On promise
  /// that nothing moves (assumed default on #137, UX-5).
  func beginReveal(quickly: Bool) {
    let fromRevealedCard = phase == .revealed
    if quickly || isAlwaysOn {
      land()
    } else {
      drawFeedback += 1
      phase = fromRevealedCard ? .revealing : .morphing
    }
  }

  /// The clock `phase`'s wait is waited out on: the turn clock for the
  /// card's turn, and the clock for the orb's morph.
  private func waitClock(for phase: RevealPhase) -> any Clock<Duration> {
    phase == .revealing ? turnClock : clock
  }

  /// Lands the card face up, and plays the reveal's haptic once for it.
  private func land() {
    phase = .revealed
    revealFeedback += 1
  }

  /// Opens the revealed card's detail.
  private func openDetail() {
    destination = revealedCard.map(DrawDestination.cardDetail)
  }
}
