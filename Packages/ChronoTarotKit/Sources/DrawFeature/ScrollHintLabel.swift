import DesignSystem
import SwiftUI

/// The scroll hint's words: "Scroll", and a finger pointing the way the wearer's
/// goes. VoiceOver reads the word alone.
struct ScrollHintLabel: View {
  var body: some View {
    HStack(spacing: Spacing.small) {
      Image(systemName: "hand.point.up.fill")
        .accessibilityHidden(true)
      DrawCopy.scrollHint
        .text
        .accessibilityIdentifier("draw.scrollHint")
    }
  }
}
