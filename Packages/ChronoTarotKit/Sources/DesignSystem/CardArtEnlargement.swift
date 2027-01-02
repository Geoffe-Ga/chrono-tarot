public import SwiftUI

/// How a card detail page shows its art at the full width of the screen:
/// whether it is open, which the feature's model holds (ARCH-11), and what
/// VoiceOver reads for it, in the feature's words.
@MainActor
public struct CardArtEnlargement {
  // MARK: Lifecycle

  /// An enlargement shown while `isOpen`. The art on the page is a button
  /// VoiceOver reads as `buttonLabel`, and the art at full width an image it
  /// reads as `cardLabel`.
  public init(isOpen: Binding<Bool>, buttonLabel: String, cardLabel: String) {
    self._isOpen = isOpen
    self.buttonLabel = buttonLabel
    self.cardLabel = cardLabel
  }

  // MARK: Internal

  @Binding var isOpen: Bool

  let buttonLabel: String
  let cardLabel: String

  /// The button that opens it.
  var opening: ArtOpening {
    ArtOpening(label: buttonLabel) { isOpen = true }
  }
}
