import SwiftUI

/// Draws a view as far up as the bounce around it has lifted the card.
struct NudgedLift: ViewModifier {
  // MARK: Internal

  func body(content: Content) -> some View {
    content.offset(y: -lift)
  }

  // MARK: Private

  @Environment(\.nudgeLift) private var lift
}
