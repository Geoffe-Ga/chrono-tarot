import DesignSystem
import SwiftUI

/// The touches of the screen a drawn card is on. The card is narrower than the
/// screen, and the hint says "Scroll" without saying where, so a vertical
/// swipe anywhere puts it away. A touch beside it tells the model that the
/// wearer is there.
struct CardTouches: ViewModifier {
  // MARK: Internal

  let model: DrawModel

  /// Whether a card is on screen. The draw control takes no swipe.
  let isOn: Bool

  func body(content: Content) -> some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        // Under the card, so a tap on the card never reaches it.
        Color.clear
          .contentShape(Rectangle())
          .onTapGesture(perform: model.noteTapBesideCard)
          .accessibilityHidden(true)
      }
      .simultaneousGesture(swipe, isEnabled: isOn)
      .onChange(of: isDragging) { model.noteTouch(.drag, isDown: isDragging) }
  }

  // MARK: Private

  /// Whether a finger is dragging. The system clears it when the drag ends,
  /// and when it is taken away, as when the page turns.
  @GestureState private var isDragging = false

  private var swipe: some Gesture {
    DragGesture(minimumDistance: Spacing.large)
      .updating($isDragging) { _, isDragging, _ in isDragging = true }
      .onEnded { model.swipeCard(width: $0.translation.width, height: $0.translation.height) }
  }
}
