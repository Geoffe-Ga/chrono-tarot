import DesignSystem
import SwiftUI
import TarotCore

/// What sits over the drawn card at full height: at its top, that it was not
/// saved, the scroll hint for a wearer who seems stuck, and a card of the
/// day's moon-phase stamp, whose name gives way where the card is too narrow
/// for it; at its foot, "Reversed" and the info button that opens card detail
/// (FR-DRAW-4, FR-DRAW-5).
///
/// The words over the card are notices, not controls: `cardNotice` makes
/// every one of them pass taps and swipes through to the card beneath, so a
/// tap on one skips the turn or opens detail and a swipe that starts on one
/// puts the card away, as on the card itself (#121). The info button is the
/// one control here, and keeps its own target.
struct CardOverlay: View {
  // MARK: Internal

  /// The reveal on screen.
  let reveal: RevealScreen

  /// Whether the card on show did not reach the journal.
  let showsNotSaved: Bool

  /// How the foot lays out for the wearer's text size (#130).
  let foot: CardFoot

  /// What the info button does: opens card detail.
  let showInfo: @MainActor () -> Void

  /// Told as a finger goes down on the info button, and comes off.
  let press: @MainActor (Bool) -> Void

  /// Where the scroll hint does not fit the card with the not-saved line or
  /// "Reversed", the hint gives way: together they ran past the card, and the
  /// first word went off the top of the 40 mm screen (re: #58). With neither,
  /// the hint always shows, so a wearer learns to scroll at any text size.
  var body: some View {
    if reveal.showsScrollHint, showsNotSaved || reveal.showsReversedLabel {
      ViewThatFits(in: .vertical) {
        notices(showsScrollHint: true)
        notices(showsScrollHint: false)
      }
    } else {
      notices(showsScrollHint: reveal.showsScrollHint)
    }
  }

  /// "Reversed", on the line where a card's name goes: under the name in
  /// card detail, and at the foot of the card here, where the reveal shows
  /// the art and no name (owner ruling on #29). Not colour alone (A11Y-4).
  /// It is one word and stays whole: at the largest text sizes it is wider
  /// than the 40 mm watch's card and runs over the card's sides, rather than
  /// break into lines of a letter or three (re: #58).
  var reversedLabel: some View {
    cardNotice(DrawCopy.reversed.text.fixedSize())
      .padding(Spacing.small)
      // Read as part of the card's label, which already says reversed.
      .accessibilityHidden(true)
      .accessibilityIdentifier("draw.reversed")
  }

  /// The info button, which opens card detail: a small icon with a hit
  /// target of the full minimum size.
  var infoButton: some View {
    Button(action: showInfo) {
      Image(systemName: "info.circle.fill")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.onDeck, Palette.scrim)
        .frame(minWidth: Spacing.tapTarget, minHeight: Spacing.tapTarget)
        .nudged()
        .contentShape(Rectangle())
    }
    .buttonStyle(CardPressStyle(press: press))
    .accessibilityLabel(DrawCopy.infoButton.text)
    .accessibilityIdentifier("draw.info")
  }

  /// A card of the day's moon-phase stamp, on one line: its name gives way to
  /// its symbol where the card is too narrow for both, as on the smallest
  /// watch or at larger text, rather than cover the art with a broken word.
  /// VoiceOver hears the name in the card's label, and card detail shows it.
  func stampNotice(_ name: Text, symbolName: String) -> some View {
    ViewThatFits(in: .horizontal) {
      MoonPhaseStamp(name: name, symbolName: symbolName)
        .fixedSize()
      MoonPhaseStamp(name: name, symbolName: symbolName, showsName: false)
    }
  }

  // MARK: Private

  /// The foot of the card: the "Reversed" label, when the card is reversed,
  /// and the info button. Side by side where the card is wide enough for
  /// both; the label above the button on a narrower card, as on the 40 mm
  /// watch, and at the accessibility text sizes. The two then never overlap,
  /// and the button keeps its 44 pt target (#130, A11Y-2).
  @ViewBuilder
  private var cardFoot: some View {
    switch foot {
    case .beside:
      ViewThatFits(in: .horizontal) {
        besideFoot
        stackedFoot
      }

    case .stacked:
      stackedFoot
    }
  }

  /// The label at the leading corner and the button at the trailing one.
  private var besideFoot: some View {
    HStack(alignment: .bottom, spacing: .zero) {
      if reveal.showsReversedLabel {
        reversedLabel
      }
      Spacer(minLength: .zero)
      if reveal.showsInfoButton {
        infoButton
      }
    }
  }

  /// The label above the button.
  private var stackedFoot: some View {
    VStack(alignment: .leading, spacing: .zero) {
      if reveal.showsReversedLabel {
        reversedLabel
      }
      if reveal.showsInfoButton {
        infoButton
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
    }
  }

  /// Everything over the card, with the scroll hint or without it.
  private func notices(showsScrollHint: Bool) -> some View {
    VStack(spacing: Spacing.small) {
      if showsNotSaved {
        cardNotice(NotSavedLine())
      }
      if showsScrollHint {
        cardNotice(ScrollHintLabel())
      }
      if let stamp = reveal.stamp {
        cardNotice(stampNotice(DrawCopy.moonPhase(stamp).text, symbolName: stamp.symbolName))
          .accessibilityHidden(true)
          .accessibilityIdentifier("draw.stamp")
      }
      Spacer(minLength: .zero)
      cardFoot
    }
  }

  /// A notice over the card, on the scrim, that no touch hits: a tap or a
  /// swipe on it reaches the card beneath (#121). VoiceOver still finds it,
  /// which hit-testing does not decide. It takes every line its words need,
  /// so at the accessibility text sizes it wraps rather than truncates where
  /// the card leaves it too little height (A11Y-2, re: #146). Its backing's
  /// corners are ``Corner/notice``, not a capsule's, so a wrapped line's
  /// words stay on the scrim rather than spill onto the art. It bounces with
  /// the card.
  private func cardNotice(_ notice: some View) -> some View {
    notice
      .font(Typography.caption)
      .foregroundStyle(Palette.onDeck)
      .fixedSize(horizontal: false, vertical: true)
      .padding(Spacing.small)
      .background(Palette.scrim, in: RoundedRectangle(cornerRadius: Corner.notice))
      .nudged()
      .allowsHitTesting(false)
  }
}
