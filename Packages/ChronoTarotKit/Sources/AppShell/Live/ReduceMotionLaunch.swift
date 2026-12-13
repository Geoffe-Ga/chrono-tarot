#if DEBUG
import DesignSystem
import SwiftUI

/// Turns Reduce Motion on for every view below the app's root when a UI test
/// launched the app with `-ChronoTarotUITestReduceMotion` (QE-8, re: #188).
///
/// The features read Reduce Motion through `\.accessibilityReduceMotion`,
/// which SwiftUI offers read-only; it reads the value this modifier writes
/// through `\._accessibilityReduceMotion`, SwiftUI's settable form of the
/// same setting. So the reveal, the morph, the flip and the gradient all see
/// Reduce Motion on, through the environment they already read, with no flag
/// of their own (UX-2). Off, it leaves the wearer's setting as it is, and on
/// it never turns Reduce Motion off.
///
/// On, it also lays a one-point probe over the root, which names the reveal
/// style the features choose (``ReduceMotionProbe``), so a UI test can check
/// the override reached them through accessibility rather than by timing an
/// animation. Only the Debug-only launch hook uses it (`DebugLaunchHooks`),
/// so the whole file is compiled out of Release.
struct ReduceMotionLaunch: ViewModifier {
  /// The setting the modifier writes, which every view reads back through
  /// `\.accessibilityReduceMotion`.
  static var setting: WritableKeyPath<EnvironmentValues, Bool> {
    \._accessibilityReduceMotion
  }

  /// Whether the launch turned the override on.
  let isOn: Bool

  func body(content: Content) -> some View {
    content
      .overlay(alignment: .topLeading) {
        if isOn {
          ReduceMotionProbe()
        }
      }
      .transformEnvironment(Self.setting) { $0 = Self.reducesMotion(wearer: $0, isOn: isOn) }
  }

  /// Reduce Motion as the views below the root read it: on when the wearer
  /// turned it on or the launch did.
  static func reducesMotion(wearer: Bool, isOn: Bool) -> Bool {
    wearer || isOn
  }
}
#endif
