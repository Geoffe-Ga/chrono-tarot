public import SwiftUI

public extension View {
  /// Keeps `bar` in view at the foot of this list or page, above the page
  /// dots, and the last of the content clear of it. What scrolls under it
  /// fades out with `safeAreaBar(edge:)`, where the system can: always on the
  /// watch, and not on the package's macOS 15 test host, where it is new in
  /// macOS 26.
  @ViewBuilder
  func bottomBar(@ViewBuilder _ bar: () -> some View) -> some View {
    if #available(macOS 26.0, *) {
      safeAreaBar(edge: .bottom, content: bar)
    } else {
      safeAreaInset(edge: .bottom, content: bar)
    }
  }
}
