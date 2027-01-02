public import SwiftUI

// MARK: - ClockRowLayout

/// Lays a row of controls level with the clock, over the page. The row takes
/// no height from the page, and the page does not move when the row comes or
/// goes.
///
/// It is not a toolbar. On watchOS 26.2 a toolbar needs a navigation stack,
/// whose bar is 7.5 to 9 points taller than the clock's strip and would take
/// them from the orb and the card, and it wraps an item in nested elements
/// that each take its identifier (docs/adr/0020, #281).
struct ClockRowLayout<Row: View>: ViewModifier {
  @ViewBuilder let row: () -> Row

  func body(content: Content) -> some View {
    content.overlay(alignment: .topLeading) {
      GeometryReader { proxy in
        let barHeight = proxy.safeAreaInsets.top
        row().offset(y: ClockRow.top(barHeight: barHeight) - barHeight)
      }
    }
  }
}

public extension View {
  /// Lays `row`, controls each ``Spacing/tapTarget`` tall, at the top left of
  /// the screen, level with the clock. This view must start at the foot of
  /// the clock's strip, as a page that fills the safe area does.
  func clockRow(@ViewBuilder _ row: @escaping () -> some View) -> some View {
    modifier(ClockRowLayout(row: row))
  }
}

#Preview("Level with the clock") {
  Color.clear.clockRow {
    Image(systemName: "gearshape.fill").frame(width: Spacing.tapTarget, height: Spacing.tapTarget)
  }
}
