import SwiftUI

/// A keyword chip's surface: a capsule of glass, or an opaque capsule with
/// the edge its finish gives it (UX-2). Glass is applied after the chip's
/// other appearance modifiers (DS-3), and never reacts to touch.
struct ChipSurface: ViewModifier {
  /// How the chip is finished.
  let finish: SurfaceFinish

  func body(content: Content) -> some View {
    if #available(macOS 26.0, *), case .glass = finish {
      content.glassEffect(.regular, in: .capsule)
    } else {
      content.background {
        Capsule()
          .fill(Palette.chipFill)
          .overlay {
            if let edge = finish.edge {
              Capsule().strokeBorder(edge.color, lineWidth: edge.width)
            }
          }
      }
    }
  }
}
