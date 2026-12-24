import DesignSystem
import SwiftUI

/// The words above the orb at the draw control: the deck's name, the prompt
/// and the not-saved line, laid out as the stage's `fit` says (FR-DRAW-1,
/// FR-DRAW-4). Where the page is too short for the prompt and an orb of a
/// tap target, as on the 40 mm watches, the prompt gives way; the deck's
/// name and the not-saved line never do (docs/SPEC.md 15, #175).
struct DrawWords: View {
  /// The deck's name, once it has loaded.
  let deckName: String?

  /// Whether the not-saved line shows.
  let showsNotSaved: Bool

  /// The layout the stage is trying.
  let fit: OrbStageFit

  var body: some View {
    VStack(spacing: fit.spacing) {
      if let deckName {
        Text(verbatim: deckName)
          .font(Typography.caption)
          .foregroundStyle(Palette.secondaryText)
          .accessibilityIdentifier("draw.deckName")
      }
      if fit.showsPrompt {
        DrawCopy.prompt
          .text
          .font(Typography.body)
          .foregroundStyle(Palette.secondaryText)
      }
      if showsNotSaved {
        NotSavedLine()
      }
    }
    .multilineTextAlignment(.center)
    // The orb below takes what height is left, so the words take theirs
    // first and wrap rather than truncate (A11Y-2).
    .fixedSize(horizontal: false, vertical: true)
  }
}
