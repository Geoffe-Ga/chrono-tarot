import SwiftUI
@testable import DesignSystem

/// A view filled with the surface of the look it reads from the environment,
/// or white if it reads none, so a test can draw it and see which it read.
struct LookProbe: View {
  // MARK: Internal

  var body: some View {
    look?.surface.color ?? Palette.onDeck
  }

  // MARK: Private

  @Environment(\.deckLook) private var look
}
