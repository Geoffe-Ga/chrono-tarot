import SwiftUI

/// Groups the stage's glass in one `GlassEffectContainer` (DS-3), so the orb
/// and the outline can morph into each other. With no glass there is nothing
/// to group. Glass is new in macOS 26, the package's test host is macOS 15,
/// and every watch the app runs on has it.
struct GlassStage: ViewModifier {
  let appearance: GlassAppearance

  func body(content: Content) -> some View {
    if #available(macOS 26.0, *), appearance == .glass {
      GlassEffectContainer { content }
    } else {
      content
    }
  }
}
