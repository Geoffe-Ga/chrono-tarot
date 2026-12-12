import DesignSystem
import SwiftUI

/// The line saying the card on show could not be saved (FR-DRAW-4): under
/// the draw control, and over the card on the reveal. Not colour alone
/// (A11Y-4).
struct NotSavedLine: View {
  var body: some View {
    DrawCopy.notSaved
      .text
      .font(Typography.caption)
      .foregroundStyle(Palette.warning)
      .accessibilityIdentifier("draw.notSaved")
  }
}
