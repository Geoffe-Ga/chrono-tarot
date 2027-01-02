import DesignSystem
import SwiftUI

/// The scroll hint's words: "Scroll", and a finger pointing the way the wearer's
/// goes. VoiceOver reads the word alone. Like "Reversed", it stays whole: at the
/// largest text it runs over the sides of the 40 mm watch's card rather than
/// break the word.
struct ScrollHintLabel: View {
  var body: some View {
    HStack(spacing: Spacing.small) {
      Image(systemName: "hand.point.up.fill")
        .accessibilityHidden(true)
      DrawCopy.scrollHint
        .text
        .accessibilityIdentifier("draw.scrollHint")
    }
    .fixedSize()
  }
}
