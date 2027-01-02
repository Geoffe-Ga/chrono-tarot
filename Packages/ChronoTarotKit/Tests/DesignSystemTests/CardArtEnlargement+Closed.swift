import SwiftUI
@testable import DesignSystem

extension CardArtEnlargement {
  /// An enlargement that stays closed, for a page whose art is not opened.
  static var closed: Self {
    Self(isOpen: .constant(false), buttonLabel: "Enlarge", cardLabel: "The Tower")
  }
}
