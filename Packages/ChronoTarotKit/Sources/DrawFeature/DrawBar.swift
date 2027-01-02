import DesignSystem
import SwiftUI

/// What Draw lays level with the clock: the gear that opens Settings
/// (SPEC 6.1) and, beside it, the card of the day's control. Each is shown
/// only while `screen` offers it, and neither takes height from the page or
/// moves it (#281).
struct DrawBar: View {
  // MARK: Internal

  /// The screen as `DrawScreen` decided it.
  let screen: DrawScreen

  /// Opens Settings.
  let showSettings: @MainActor () -> Void

  /// Draws or shows today's card.
  let drawDaily: @MainActor () -> Void

  var body: some View {
    HStack(spacing: .zero) {
      if screen.offersSettings {
        gear
      }
      if let daily = screen.dailyControl {
        DailyCardButton(control: daily, action: drawDaily)
      }
    }
  }

  // MARK: Private

  /// An icon with a hit target of the full minimum size.
  private var gear: some View {
    Button(action: showSettings) {
      Image(systemName: "gearshape.fill")
        .font(Typography.cardTitle)
        .foregroundStyle(Palette.onDeckSecondary)
        .frame(width: Spacing.tapTarget, height: Spacing.tapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(DrawCopy.settingsButton.text)
    .accessibilityIdentifier("draw.settings")
  }
}
