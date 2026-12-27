import SwiftUI

/// Softens content scrolling under the controls at a scroll view's top edge
/// with `scrollEdgeEffectStyle(_:for:)`, where the system can: always on the
/// watch, and not on the package's macOS 15 test host, where it is new in
/// macOS 26.
struct TopScrollEdge: ViewModifier {
  func body(content: Content) -> some View {
    if #available(macOS 26.0, *) {
      content.scrollEdgeEffectStyle(.soft, for: .top)
    } else {
      content
    }
  }
}
