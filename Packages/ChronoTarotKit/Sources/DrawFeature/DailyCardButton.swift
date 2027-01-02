import DesignSystem
import SwiftUI

/// The card of the day's control (``DailyControl``): a symbol over one word.
///
/// It is as tall as the gear beside it and keeps one width at every text
/// size, so it never reaches the clock. Where larger text leaves the word no
/// room, the symbol stands alone rather than truncate it (A11Y-2). VoiceOver
/// always reads what the control does (docs/SPEC.md 15, #281).
struct DailyCardButton: View {
  // MARK: Internal

  /// What the control says.
  let control: DailyControl

  /// Draws or shows today's card.
  let action: @MainActor () -> Void

  var body: some View {
    Button(action: action) {
      ViewThatFits {
        VStack(spacing: .zero) {
          symbol
          DrawCopy.dailyWord.text.font(Typography.caption)
        }
        symbol
      }
      .foregroundStyle(Palette.onDeck)
      .frame(width: ClockRow.wordWidth, height: Spacing.tapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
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
