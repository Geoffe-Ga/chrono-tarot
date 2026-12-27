import SwiftUI

/// Extends a view under the bars beside it with `backgroundExtensionEffect()`,
/// where the system can: always on the watch, and not on the package's macOS
/// 15 test host, where it is new in macOS 26.
struct BackgroundExtension: ViewModifier {
  func body(content: Content) -> some View {
    if #available(macOS 26.0, *) {
      content.backgroundExtensionEffect()
    } else {
      content
    }
  }
}
