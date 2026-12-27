#if DEBUG
public import SwiftUI

public extension EnvironmentValues {
  /// Whether the draw stage lays its Reduce Motion probe
  /// (``ReduceMotionProbe``). Only the Debug-only launch hook a UI test
  /// starts the app with turns it on (QE-8, re: #188, #195).
  @Entry var showsReduceMotionProbe = false
}

/// A one-point accessibility element that names the reveal style the draw
/// stage chose from the Reduce Motion it read (``RevealStyle``), so a UI test
/// reads the decision the reveal itself makes, not one made at the root
/// (QE-8, re: #188, #195). It draws nothing and takes no touches.
///
/// Only ``ReduceMotionProbing`` lays it, and only while the environment's
/// `showsReduceMotionProbe` is on, so the whole file is compiled out of
/// Release.
struct ReduceMotionProbe: View {
  /// The probe's accessibility identifier.
  static let identifier = "debug.revealStyle"

  /// The reveal style the stage chose.
  let style: RevealStyle

  var body: some View {
    Color.clear
      .frame(width: 1, height: 1)
      .accessibilityElement()
      .accessibilityLabel(Text(verbatim: "Reveal style"))
      .accessibilityValue(Text(verbatim: Self.value(for: style)))
      .accessibilityIdentifier(Self.identifier)
      .allowsHitTesting(false)
  }

  /// The probe's value for `style`.
  static func value(for style: RevealStyle) -> String {
    switch style {
    case .turnOver: "turn over"
    case .crossFade: "cross-fade"
    }
  }
}
#endif
