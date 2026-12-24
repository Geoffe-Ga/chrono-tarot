import DesignSystem
import SwiftUI

/// The card of the day's control (``DailyControl``): a symbol and its words,
/// wrapping in the width the gear leaves.
///
/// It is as tall as the gear at every text size, so it never pushes the orb
/// down the page. Where the two do not fit that height, as on the smallest
/// watch, the words stand alone, and where larger text leaves even them no
/// room, the symbol does, rather than truncate them (A11Y-2). VoiceOver
/// always reads the words, as it does when the prompt gives way to the orb
/// on the smallest watch (docs/SPEC.md 15, #175).
struct DailyCardButton: View {
  // MARK: Internal

  /// What the control says.
  let control: DailyControl

  /// Draws or shows today's card.
  let action: @MainActor () -> Void

  var body: some View {
    Button(action: action) {
      ViewThatFits(in: .vertical) {
        HStack(spacing: Spacing.small) {
          symbol
          words
        }
        words
        symbol
      }
      .foregroundStyle(Palette.primaryText)
      .frame(minWidth: Spacing.tapTarget, alignment: .leading)
      .frame(height: Spacing.tapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .opacity(control.isOffered ? 1 : 0)
    .disabled(!control.isOffered)
    .accessibilityHidden(!control.isOffered)
    .accessibilityLabel(control.title.text)
    .accessibilityValue(control.stamp?.text ?? Text(verbatim: ""))
    .accessibilityIdentifier("draw.daily")
  }

  // MARK: Private

  private var words: some View {
    control.title
      .text
      .font(Typography.caption)
      .multilineTextAlignment(.leading)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var symbol: some View {
    Image(systemName: control.symbolName)
      .font(Typography.body)
      // The button's own label and value say all it shows.
      .accessibilityHidden(true)
  }
}
