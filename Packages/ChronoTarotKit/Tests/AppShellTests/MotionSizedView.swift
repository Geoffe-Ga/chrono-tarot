import DesignSystem
import SwiftUI

/// A view as wide as the reveal style it reads from the environment says, so
/// a test can draw it off screen and see which Reduce Motion it read, as the
/// features' views read it (re: #188).
struct MotionSizedView: View {
  // MARK: Internal

  static let turnOverWidth: CGFloat = 10
  static let crossFadeWidth: CGFloat = 20

  var body: some View {
    let style = RevealStyle(reduceMotion: reduceMotion)
    Rectangle().frame(width: style == .crossFade ? Self.crossFadeWidth : Self.turnOverWidth, height: 10)
  }

  // MARK: Private

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
}
