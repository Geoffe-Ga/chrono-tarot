import SwiftUI

/// A keyword chip's surface: a capsule of glass, or an opaque capsule with
/// the edge its finish gives it (UX-2), in the deck's surface colour once a
/// deck's look is known. Glass is applied after the chip's other appearance
/// modifiers (DS-3), and never reacts to touch.
struct ChipSurface: ViewModifier {
  // MARK: Internal

  /// How the chip is finished.
  let finish: SurfaceFinish

  func body(content: Content) -> some View {
    if #available(macOS 26.0, *), case .glass = finish {
      content.glassEffect(.regular.tint(look?.surface.color), in: .capsule)
    } else {
      content.background {
        Capsule()
          .fill(look?.surface.color ?? Palette.chipFill)
          .overlay {
            if let edge = finish.edge {
              Capsule().strokeBorder(edge.color, lineWidth: edge.width)
            }
          }
      }
    }
  }

  // MARK: Private

  @Environment(\.deckLook) private var look
}
