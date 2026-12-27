public import SwiftUI

/// How custom glass is drawn for the wearer's settings (UX-2).
public enum GlassAppearance: Hashable, Sendable {
  /// Liquid Glass, tinted by the deck.
  case glass

  /// An opaque fill in the same token colour, with no glass.
  case opaque

  // MARK: Lifecycle

  /// The appearance for the wearer's settings: opaque under Reduce
  /// Transparency or Increase Contrast, where custom glass falls back to
  /// opaque token colours, and glass otherwise. System glass adapts by
  /// itself; this is for the orb's own `glassEffect`.
  public init(reduceTransparency: Bool, contrast: ColorSchemeContrast) {
    self = reduceTransparency || contrast == .increased ? .opaque : .glass
  }
}
