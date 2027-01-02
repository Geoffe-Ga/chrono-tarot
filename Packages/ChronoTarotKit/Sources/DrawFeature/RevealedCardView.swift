import DesignSystem
import SwiftUI

/// The drawn card at full height: while the orb morphs, the space it will
/// fill, around which the stage draws the outline; then the card turning over.
/// A tap skips the morph and the turn, or opens detail. ``CardTouches`` takes
/// the swipe that puts it away.
///
/// For a wearer who seems stuck, the card bounces under the scroll hint. Only
/// what is drawn is lifted: the card and its info button stay where they can
/// be touched, so a tap or a swipe is never lost to the bounce.
struct RevealedCardView: View {
  // MARK: Internal

  /// The reveal on screen.
  let reveal: RevealScreen

  /// Whether the card did not reach the journal.
  let showsNotSaved: Bool

  /// Whether Double Tap draws again now.
  let answersDoubleTap: Bool

  let model: DrawModel

  var body: some View {
    // The card lies over a still space of its own size. As the view the
    // bounce is hung on, it stayed put on watchOS 26.2 while the notices over
    // it bounced, however it was lifted; over the space it moves with them
    // (found on video, #280).
    CardSpace(aspectRatio: reveal.card.aspectRatio)
      .overlay { card }
      .overlay {
        CardOverlay(
          reveal: reveal,
          showsNotSaved: showsNotSaved,
          foot: CardFoot.arrangement(for: dynamicTypeSize),
          showInfo: model.showInfo,
          press: press,
        )
      }
      .nudges(reveal.nudges, isOn: reveal.showsScrollHint)
      .id(reveal.card)
      .background { drawAgain }
      // The quiet before the hint is waited out here, where the card is, so
      // it ends when the card leaves (ARCH-8).
      .task(id: model.hintWait) { await model.offerHintWhenStuck() }
      .onChange(of: scenePhase, initial: true) { model.noteActive(scenePhase == .active) }
  }

  // MARK: Private

  @Environment(\.scenePhase) private var scenePhase

  /// The wearer's text size, which decides how the card's foot lays out.
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  private var card: some View {
    Button(action: model.tapCard) {
      face
        .nudged()
        .contentShape(Rectangle())
    }
    .buttonStyle(CardPressStyle(press: press))
    .accessibilityLabel(Text(verbatim: reveal.card.accessibilityLabel))
    .accessibilityHint(reveal.cardHint.text)
    .accessibilityIdentifier(reveal.cardIdentifier)
    .accessibilityAction(named: DrawCopy.backToDraw.text, model.returnToDrawControl)
  }

  @ViewBuilder
  private var face: some View {
    if reveal.showsOutline {
      CardSpace(aspectRatio: reveal.card.aspectRatio)
    } else {
      RevealingCard(
        imageURL: reveal.card.imageURL,
        aspectRatio: reveal.card.aspectRatio,
        isReversed: reveal.isReversed,
        isSettled: reveal.isSettled,
      )
    }
  }

  /// Double Tap's draw-again on a revealed card, which has no draw control
  /// on screen: a control under the card that no touch reaches and VoiceOver
  /// skips, which offers Back to Draw instead, so it answers Double Tap alone
  /// (assumed default on #30).
  private var drawAgain: some View {
    Button(action: model.requestDraw) { Color.clear }
      .buttonStyle(.plain)
      .handGestureShortcut(.primaryAction, isEnabled: answersDoubleTap)
      .accessibilityHidden(true)
  }

  /// Tells the model that a finger went down on the card, or came off.
  private func press(_ isDown: Bool) {
    model.noteTouch(.press, isDown: isDown)
  }
}
