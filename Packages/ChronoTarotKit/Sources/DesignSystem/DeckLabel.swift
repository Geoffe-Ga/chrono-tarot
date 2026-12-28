public import SwiftUI

// MARK: - DeckLabel

/// Colours a button's label to be read on its ground, while a deck's look is
/// on. A disabled button keeps the system's label, which says it is disabled.
struct DeckLabel: ViewModifier {
  // MARK: Internal

  /// What the label lies on.
  let ground: DeckLabelGround

  func body(content: Content) -> some View {
    if let color = Self.color(on: ground, look: look, isEnabled: isEnabled) {
      content.foregroundStyle(color)
    } else {
      content
    }
  }

  /// The label's colour, or `nil` to leave it to the system.
  static func color(on ground: DeckLabelGround, look: DeckLook?, isEnabled: Bool) -> Color? {
    guard isEnabled, let look else {
      return nil
    }

    return switch ground {
    case .tint: look.onTint.color
    case .backdrop: Palette.onDeck
    }
  }

  // MARK: Private

  @Environment(\.deckLook) private var look
  @Environment(\.isEnabled) private var isEnabled
}

public extension View {
  /// Colours this button label to be read on `ground` in the deck's look.
  func deckLabel(on ground: DeckLabelGround) -> some View {
    modifier(DeckLabel(ground: ground))
  }
}
