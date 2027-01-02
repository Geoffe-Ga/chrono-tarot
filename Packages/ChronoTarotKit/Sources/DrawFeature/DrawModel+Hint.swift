import DesignSystem
import Settings

/// The hint that scrolling puts a card away: the card bounces under the word
/// "Scroll" and a pointing finger. It is for a wearer who seems stuck, never
/// for one who has just drawn (owner ruling, 2027-01-02).
///
/// Stuck means that a face-up card has been on screen, with the app active and
/// nothing open over it, for ``Motion/stuck`` without a touch. Whatever breaks
/// that quiet ends the hint at once and begins the quiet again.
extension DrawModel {
  /// Whether the quiet counts: the card lies face up in plain sight, no finger
  /// is on it, and the wearer has never put one away.
  var canOfferHint: Bool {
    phase == .revealed
      && !isScrollHintRetired
      && !isDrawing
      && destination == nil
      && !hint.isCovered
      && isOnScreen
      && hint.isAppActive
      && !isAlwaysOn
      && !hint.isTouched
  }

  /// Whether the hint is over the card.
  var showsScrollHint: Bool {
    canOfferHint && hint.isOffered
  }

  /// What the wait runs on.
  var hintWait: HintWait {
    HintWait(isWaiting: canOfferHint, restarts: hint.restarts)
  }

  /// Waits out the quiet on the clock and then offers the hint. The card
  /// bounces a few times and rests with the hint still on it, and bounces
  /// again after each further quiet as long. The view runs it in a task keyed
  /// on ``hintWait``, so a touch or anything else that breaks the quiet
  /// cancels it.
  func offerHintWhenStuck() async {
    let waiting = hintWait
    var quiet = Motion.stuck
    while waiting.isWaiting {
      do {
        try await clock.sleep(for: quiet)
      } catch {
        return
      }
      guard hintWait == waiting else {
        return
      }

      hint.offer()
      quiet = Motion.nudge + Motion.stuck
    }
  }

  /// A finger going down on the card's screen in `touch`, or coming off.
  func noteTouch(_ touch: CardTouch, isDown: Bool) {
    hint.note(touch, isDown: isDown)
  }

  /// A tap beside the card, which does nothing but show that the wearer is
  /// there.
  func noteTapBesideCard() {
    hint.restart()
  }

  /// The app coming to the front, or leaving it, as the card's view reads it
  /// from its scene.
  func noteActive(_ isActive: Bool) {
    hint.isAppActive = isActive
    hint.restart()
  }

  /// Writes the hint's retirement to the settings, once it is retired, so it
  /// stays retired at the next launch. The view runs it in a task keyed on
  /// `isScrollHintRetired` (ARCH-8).
  func rememberScrollHint() async {
    guard isScrollHintRetired else {
      return
    }

    await settings.set(.scrollHintRetired, to: true)
  }
}

public extension DrawModel {
  /// Something of AppShell's opening over Draw, such as the notice of a lost
  /// deck (docs/adr/0039), or closing. The hint waits for it to close.
  func noteCovered(_ isCovered: Bool) {
    hint.isCovered = isCovered
    hint.restart()
  }
}
