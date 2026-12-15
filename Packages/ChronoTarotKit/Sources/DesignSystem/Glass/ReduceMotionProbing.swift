#if DEBUG
import SwiftUI

/// Lays the Reduce Motion probe (``ReduceMotionProbe``) over the draw stage,
/// from the Reduce Motion the stage read for its own morph, when the
/// environment asks for it (QE-8, re: #195). Only the Debug-only launch hook
/// asks, so the whole file is compiled out of Release.
struct ReduceMotionProbing: ViewModifier {
  // MARK: Internal

  /// Reduce Motion as the stage read it.
  let reduceMotion: Bool

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .topLeading) {
        if showsProbe {
          ReduceMotionProbe(style: RevealStyle(reduceMotion: reduceMotion))
        }
      }
  }

  // MARK: Private

  @Environment(\.showsReduceMotionProbe) private var showsProbe
}
#endif
