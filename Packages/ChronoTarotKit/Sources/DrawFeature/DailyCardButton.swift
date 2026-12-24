import DesignSystem
import SwiftUI

/// The card of the day's control (``DailyControl``): a symbol and its words,
/// wrapping in the width the gear leaves.
///
/// It is as tall as the gear at every text size, so it never pushes the orb
/// down the page. Where larger text leaves the words no room in that height,
/// the symbol stands alone rather than truncate them (A11Y-2), and VoiceOver
/// still reads them, as the prompt gives way to the orb on the smallest
/// watch (docs/SPEC.md 15, #175).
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
          control.title
            .text
            .font(Typography.caption)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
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

  private var symbol: some View {
    Image(systemName: control.symbolName)
      .font(Typography.body)
      // The button's own label and value say all it shows.
      .accessibilityHidden(true)
  }
}
