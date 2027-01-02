import DesignSystem
import SwiftUI

/// The words with the orb at the draw control: the deck's name and what went
/// wrong, the not-saved line and the line saying the card of the day could
/// not be looked for, laid out as the stage's `fit` says (FR-DRAW-1,
/// FR-DRAW-4). None of them ever gives way, and none tells the wearer to tap
/// the orb, which draws the eye itself (docs/SPEC.md 15, #281). They are above
/// the orb, and below it where the page scrolls. There, what went wrong comes
/// first, because only a line or two shows until the wearer scrolls
/// (re: #58).
struct DrawWords: View {
  // MARK: Internal

  /// The deck's name, once it has loaded.
  let deckName: String?

  /// Whether the not-saved line shows.
  let showsNotSaved: Bool

  /// Whether to say that the journal could not be read for the card of the
  /// day.
  var showsDailyUnreadable = false

  /// The layout the stage is trying.
  let fit: OrbStageFit

  var body: some View {
    VStack(spacing: OrbStageFit.spacing) {
      if fit.scrolls {
        problems
      }
      if let deckName {
        Text(verbatim: deckName)
          .font(Typography.caption)
          .foregroundStyle(Palette.onDeckSecondary)
          .accessibilityIdentifier("draw.deckName")
      }
      if !fit.scrolls {
        problems
      }
    }
    .multilineTextAlignment(.center)
    // The orb below takes what height is left, so the words take theirs
    // first and wrap rather than truncate (A11Y-2).
    .fixedSize(horizontal: false, vertical: true)
  }

  // MARK: Private

  /// The lines saying what went wrong, if anything did.
  @ViewBuilder
  private var problems: some View {
    if showsNotSaved {
      NotSavedLine()
    }
    if showsDailyUnreadable {
      DrawCopy.dailyUnreadable
        .text
        .font(Typography.caption)
        .foregroundStyle(Palette.warning)
        .accessibilityIdentifier("draw.daily.unreadable")
    }
  }
}
