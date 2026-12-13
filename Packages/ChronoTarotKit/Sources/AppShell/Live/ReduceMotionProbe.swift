#if DEBUG
import DesignSystem
import SwiftUI

/// A one-point accessibility element that names the reveal style the views
/// around it choose from the Reduce Motion they read (``RevealStyle``), so a
/// UI test reads the decision the features make (QE-8, re: #188). It draws
/// nothing and takes no touches.
///
/// Only `ReduceMotionLaunch` lays it over the root, and only when a UI test
/// launched the app with the Debug-only hook, so the whole file is compiled
/// out of Release.
struct ReduceMotionProbe: View {
  // MARK: Internal

  /// The probe's accessibility identifier.
  static let identifier = "debug.revealStyle"

  var body: some View {
    Color.clear
      .frame(width: 1, height: 1)
      .accessibilityElement()
      .accessibilityLabel(Text(verbatim: "Reveal style"))
      .accessibilityValue(Text(verbatim: Self.value(for: RevealStyle(reduceMotion: reduceMotion))))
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

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
}
#endif
