#if DEBUG
import DesignSystem
import SwiftUI

/// A view as wide as whether the environment asks for the draw stage's
/// Reduce Motion probe, so a test can draw it off screen and see what the
/// launch modifier asked for (re: #195).
struct ProbeSizedView: View {
  // MARK: Internal

  static let hiddenWidth: CGFloat = 10
  static let shownWidth: CGFloat = 20

  var body: some View {
    Rectangle().frame(width: showsProbe ? Self.shownWidth : Self.hiddenWidth, height: 10)
  }

  // MARK: Private

  @Environment(\.showsReduceMotionProbe) private var showsProbe
}
#endif
